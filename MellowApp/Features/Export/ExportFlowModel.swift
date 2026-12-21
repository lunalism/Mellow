import Foundation
import UIKit

/// Auto-Lock control during rendering (owner-approved 2026-12-21): disabled only while a render runs; the PREVIOUS
/// value is restored on every completion, failure, cancel and background path.
@MainActor
protocol IdleTimerControlling: AnyObject {
    var isIdleTimerDisabled: Bool { get set }
}

extension UIApplication: IdleTimerControlling {}

/// What the user asked for when the flow started.
enum ExportIntent: Equatable, Sendable {
    case saveToPhotos
    case share
}

/// The Photos side of a retained result (ADR-025: separate from render success).
enum ExportPhotosStatus: Equatable, Sendable {
    case notSaved
    /// The change request completed without an error.
    case saved
    /// Not saved: no add-only permission, or the request failed. The result stays for Save Retry and Share.
    case failed(ExportPhotosFailure)
    /// Requested but the outcome never arrived (the app ended meanwhile). Never shown as saved; saving again needs the
    /// user's confirmation because it may duplicate the video.
    case uncertain
}

enum ExportPhotosFailure: Equatable, Sendable {
    case notAuthorized
    case failed
}

/// When a result may be removed without asking (owner-approved 2026-12-21, ADR-061): only after the Photos save was
/// confirmed successful, and only while nothing still needs the file — the share sheet is not presented (its completion
/// has not fired yet) and no Photos save is in flight. A failed, denied or uncertain save never allows it; such a result
/// is removed only by an explicit user discard. Removal touches only Mellow's own export directory, never source media
/// or Photos assets.
enum ExportCleanupRule {
    static func mayRemoveWithoutAsking(photos: ExportPhotosStatus, isShared: Bool, isSaving: Bool) -> Bool {
        photos == .saved && !isShared && !isSaving
    }

    /// An explicit user discard (any Photos state) still waits until no share or save needs the file.
    static func mayRemoveOnUserDiscard(isShared: Bool, isSaving: Bool) -> Bool {
        !isShared && !isSaving
    }
}

/// A successful render kept for this session (ADR-061 U-2 Option B), with its Photos state.
struct ExportResult: Equatable, Sendable {
    let artifact: ExportArtifact
    var photos: ExportPhotosStatus

    var isUnsaved: Bool { photos != .saved }
}

/// The visible step of the flow (ADR-061 approved screen flow).
enum ExportStage: Equatable, Sendable {
    case idle
    /// Snapshot, storage check, composition (no real progress yet).
    case preparing
    /// Encoding, with the real processed fraction; cancellable.
    case making(progress: Double)
    /// Photos change request in flight; not cancellable.
    case addingToPhotos
    /// The result panel (saved / not saved / unknown) with its actions.
    case result
}

/// A decision only the user can make (ADR-061: every moment a result could be lost or duplicated is confirmed).
enum ExportConfirmation: Equatable, Sendable, Identifiable {
    /// A new export would replace an unsaved result made from an earlier state.
    case discardForNewExport(ExportIntent)
    /// The same result is already in Photos.
    case resave
    /// The earlier save's outcome is unknown; saving again may duplicate it.
    case retryUncertain
    /// `완료` on a result that is not in Photos.
    case discardOnDone
    /// Leaving the Project (Editor close) with a result that is not in Photos.
    case discardOnLeave

    var id: String {
        switch self {
        case .discardForNewExport(let intent): return "discardForNewExport-\(intent)"
        case .resave: return "resave"
        case .retryUncertain: return "retryUncertain"
        case .discardOnDone: return "discardOnDone"
        case .discardOnLeave: return "discardOnLeave"
        }
    }
}

/// Export · Photos save · Share for one Editor session (ADR-025, ADR-060, ADR-061). Rendering is off the Main Actor
/// in the injected renderer; this model only owns state and decisions.
///
/// - Every export starts from a fresh `ExportSnapshot` of the committed Project.
/// - A retained result whose fingerprint equals the new snapshot is reused, never re-rendered (ADR-025).
/// - A retained result that is not in Photos is never removed without the user's confirmation.
/// - A result restored from disk (relaunch, reopened Editor) is handled the same way.
@Observable
@MainActor
final class ExportFlowModel {
    private(set) var stage: ExportStage = .idle
    private(set) var result: ExportResult?
    /// A render that ended without a result (cancel is not shown).
    var failure: ExportFailure?
    var confirmation: ExportConfirmation?
    /// The file handed to the share sheet; non-nil while it is presented (the result is an active consumer).
    private(set) var sharingURL: URL?
    /// The shown result was left by an earlier session (relaunch, reopened Editor) and is offered for recovery.
    private(set) var isRecovered = false

    @ObservationIgnored private let store: ExportArtifactStore
    @ObservationIgnored private let renderer: any ExportRendering
    @ObservationIgnored private let photos: any ExportPhotosSaving
    @ObservationIgnored private let idleTimer: (any IdleTimerControlling)?
    @ObservationIgnored private var renderTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var previousIdleTimerDisabled: Bool?
    /// The snapshot a pending `discardForNewExport` will render.
    @ObservationIgnored private var pendingSnapshot: ExportSnapshot?
    /// Further earlier-session results, offered one after another once the shown one is resolved.
    @ObservationIgnored private var recoveryQueue: [ExportArtifact] = []
    /// A saved result whose cleanup waits for the share sheet to close.
    @ObservationIgnored private var cleanupAfterShare = false
    /// The Editor is gone; a save that completes afterwards may still clean up its saved result.
    @ObservationIgnored private var editorIsClosed = false

    init(store: ExportArtifactStore, renderer: any ExportRendering, photos: any ExportPhotosSaving, idleTimer: (any IdleTimerControlling)?) {
        self.store = store
        self.renderer = renderer
        self.photos = photos
        self.idleTimer = idleTimer
    }

    var isBusy: Bool {
        switch stage {
        case .preparing, .making, .addingToPhotos: return true
        case .idle, .result: return false
        }
    }

    var isRendering: Bool {
        switch stage {
        case .preparing, .making: return true
        default: return false
        }
    }

    var hasUnsavedResult: Bool { result?.isUnsaved ?? false }

    /// Earlier-session results still waiting behind the shown one (tests).
    var pendingRecoveryCount: Int { recoveryQueue.count }

    private var isSaving: Bool { stage == .addingToPhotos }

    /// Waits for the render and Photos work in flight (tests and UI-test seams).
    func settle() async {
        while let task = renderTask ?? saveTask { await task.value }
    }

    // MARK: Restore (relaunch / reopened Editor)

    /// Offers every valid unresolved result left on disk (ADR-025 recovery classification; owner-approved 2026-12-21),
    /// newest first, one at a time on the result panel: save to Photos, share, or an explicit discard. `나중에` (or
    /// swiping the panel away) keeps them all on disk and they are offered again the next time the Editor opens. A result
    /// whose save outcome is unknown is never shown as saved and never retried without confirmation.
    func restore() async {
        guard result == nil, recoveryQueue.isEmpty else { return }
        let artifacts = await store.unresolvedArtifacts()
        guard result == nil, recoveryQueue.isEmpty, !editorIsClosed, !artifacts.isEmpty else { return }
        for artifact in artifacts { await store.hold(operationID: artifact.operationID) }
        guard result == nil, recoveryQueue.isEmpty, !editorIsClosed else {
            for artifact in artifacts { await store.release(operationID: artifact.operationID) }
            return
        }
        recoveryQueue = artifacts
        presentNextRecovered()
    }

    private static func status(_ record: ExportPhotosRecord) -> ExportPhotosStatus {
        switch record {
        case .notSaved: return .notSaved
        case .saveFailed: return .failed(.failed)
        case .saveRequested: return .uncertain
        case .saved: return .saved
        }
    }

    /// Shows the next earlier-session result when nothing else is on screen.
    private func presentNextRecovered() {
        guard result == nil, !isBusy, sharingURL == nil, confirmation == nil, !editorIsClosed, !recoveryQueue.isEmpty else { return }
        let artifact = recoveryQueue.removeFirst()
        result = ExportResult(artifact: artifact, photos: Self.status(artifact.manifest.photos))
        isRecovered = true
        stage = .result
    }

    /// `나중에` on a recovered result: nothing is removed; this one and the rest stay on disk and are offered again the
    /// next time the Editor opens.
    func postponeRecovery() {
        guard stage == .result, isRecovered, sharingURL == nil, let result else { return }
        let ids = [result.artifact.operationID] + recoveryQueue.map(\.operationID)
        self.result = nil
        recoveryQueue = []
        isRecovered = false
        stage = .idle
        Task { [store] in for id in ids { await store.release(operationID: id) } }
    }

    // MARK: Start

    /// `영상 저장` / `공유` on `최종 확인`.
    func start(_ intent: ExportIntent, project: VlogProject, availability: [UUID: ClipAvailability]) {
        guard !isBusy, sharingURL == nil else { return }
        let snapshot: ExportSnapshot
        do {
            snapshot = try ExportSnapshot.make(project: project, availability: availability)
        } catch {
            failure = .blocked(error)
            return
        }
        if let result {
            if result.artifact.manifest.fingerprint == snapshot.fingerprint {
                proceed(intent)
                return
            }
            if result.isUnsaved {
                pendingSnapshot = snapshot
                confirmation = .discardForNewExport(intent)
                return
            }
            discardResult()
        }
        render(snapshot, intent: intent)
    }

    // MARK: Confirmations

    func confirm(_ confirmation: ExportConfirmation) {
        self.confirmation = nil
        switch confirmation {
        case .discardForNewExport(let intent):
            guard let snapshot = pendingSnapshot else { return }
            pendingSnapshot = nil
            discardResult()
            render(snapshot, intent: intent)
        case .resave, .retryUncertain:
            if stage == .result { stage = .idle }
            beginSave()
        case .discardOnDone:
            discardResult()
            stage = .idle
            presentNextRecovered()
        case .discardOnLeave:
            // The caller leaves after this.
            discardResult()
            stage = .idle
        }
    }

    /// The user kept things as they are; nothing changes.
    func dismissConfirmation() {
        confirmation = nil
        pendingSnapshot = nil
    }

    // MARK: Render

    private func render(_ snapshot: ExportSnapshot, intent: ExportIntent) {
        generation += 1
        let current = generation
        failure = nil
        stage = .preparing
        disableIdleTimer()
        let renderer = self.renderer
        weak let model = self
        let report: @Sendable (Double) -> Void = { fraction in
            Task { @MainActor in model?.progressed(fraction, generation: current) }
        }
        renderTask = Task { [weak self] in
            do {
                let artifact = try await renderer.render(snapshot, progress: report)
                self?.rendered(artifact, intent: intent, generation: current)
            } catch {
                self?.renderEnded(ExportFailure(error), generation: current)
            }
        }
    }

    private func progressed(_ fraction: Double, generation: Int) {
        guard generation == self.generation, isRendering else { return }
        stage = .making(progress: min(1, max(0, fraction)))
    }

    private func rendered(_ artifact: ExportArtifact, intent: ExportIntent, generation: Int) {
        restoreIdleTimer()
        renderTask = nil
        guard generation == self.generation else { return }
        result = ExportResult(artifact: artifact, photos: .notSaved)
        isRecovered = false
        stage = .idle
        proceed(intent)
    }

    private func renderEnded(_ failure: ExportFailure, generation: Int) {
        restoreIdleTimer()
        renderTask = nil
        guard generation == self.generation else { return }
        stage = .idle
        if failure != .cancelled { self.failure = failure }
    }

    /// `취소` while making the video: the render stops and its operation directory is removed by the renderer.
    func cancelRendering() {
        guard isRendering else { return }
        renderTask?.cancel()
    }

    /// ADR-060: no background export — leaving the foreground cancels the render (and cleans up). A Photos request
    /// already in flight is not cancellable and simply completes.
    func appDidEnterBackground() {
        cancelRendering()
    }

    // MARK: Save / Share

    private func proceed(_ intent: ExportIntent) {
        guard let result else { return }
        switch intent {
        case .saveToPhotos:
            switch result.photos {
            case .saved: confirmation = .resave
            case .uncertain: confirmation = .retryUncertain
            case .notSaved, .failed: beginSave()
            }
        case .share:
            beginShare()
        }
    }

    /// `다시 저장` on the result panel.
    func retrySave() {
        guard stage == .result, let result else { return }
        switch result.photos {
        case .saved: confirmation = .resave
        case .uncertain: confirmation = .retryUncertain
        case .notSaved, .failed: beginSave()
        }
    }

    private func beginSave() {
        guard result != nil, !isBusy else { return }
        stage = .addingToPhotos
        saveTask = Task { [weak self] in await self?.performSave() }
    }

    /// Photos permission is requested only here (ADR-061); the file is copied, never moved.
    private func performSave() async {
        defer { saveTask = nil }
        guard let current = result else { stage = .idle; return }
        var authorization = photos.authorization
        if authorization == .notDetermined { authorization = await photos.requestAccess() }
        guard authorization == .authorized else {
            update(.failed(.notAuthorized), operationID: current.artifact.operationID)
            await persist(.saveFailed, operationID: current.artifact.operationID)
            stage = .result
            return
        }
        // Durable "requested" first: if the app ends before the outcome arrives, the result is "unknown", never saved.
        guard await persist(.saveRequested, operationID: current.artifact.operationID) else {
            update(.failed(.failed), operationID: current.artifact.operationID)
            stage = .result
            return
        }
        do {
            try await photos.saveCopy(videoAt: current.artifact.fileURL)
            update(.saved, operationID: current.artifact.operationID)
            await persist(.saved, operationID: current.artifact.operationID)
        } catch {
            update(.failed(.failed), operationID: current.artifact.operationID)
            await persist(.saveFailed, operationID: current.artifact.operationID)
        }
        stage = .result
        // The Editor closed while Photos was adding the video: a confirmed save is no longer needed.
        if editorIsClosed { cleanUpIfResolved() }
    }

    private func update(_ status: ExportPhotosStatus, operationID: UUID) {
        guard result?.artifact.operationID == operationID else { return }
        result?.photos = status
    }

    @discardableResult
    private func persist(_ record: ExportPhotosRecord, operationID: UUID) async -> Bool {
        (try? await store.setPhotos(record, operationID: operationID)) != nil
    }

    /// `공유하기` on the result panel.
    func shareResult() {
        guard stage == .result else { return }
        beginShare()
    }

    /// The share sheet is presented over whatever is showing (the result panel stays underneath).
    private func beginShare() {
        guard let result else { return }
        sharingURL = result.artifact.fileURL
    }

    /// The share sheet closed (sent or cancelled — neither is an export failure, and no delivery is claimed). A cleanup
    /// that waited for it runs now.
    func shareEnded() {
        sharingURL = nil
        if cleanupAfterShare {
            cleanupAfterShare = false
            cleanUpIfResolved()
            if result == nil, stage == .idle { presentNextRecovered() }
        }
    }

    // MARK: Done / leave

    /// `완료` on the result panel: a saved result is resolved and cleaned up; an unsaved one asks first.
    func done() {
        guard stage == .result, let result else { stage = .idle; return }
        if result.isUnsaved {
            confirmation = .discardOnDone
        } else {
            stage = .idle
            cleanUpIfResolved()
            presentNextRecovered()
        }
    }

    /// Closes the result panel and keeps the result for this session (U-2 Option B). For a recovered result this is
    /// `나중에`.
    func closeResultPanel() {
        guard stage == .result else { return }
        if isRecovered, sharingURL == nil {
            postponeRecovery()
            return
        }
        stage = .idle
    }

    /// Leaving the Editor: true when it may leave now. With an unsaved result it asks first (`discardOnLeave`).
    func requestLeave() -> Bool {
        guard !isBusy, sharingURL == nil else { return false }
        if hasUnsavedResult {
            confirmation = .discardOnLeave
            return false
        }
        return true
    }

    /// The Editor is gone: a resolved (saved) result is no longer needed. An unsaved one is never removed here; it stays
    /// on disk for recovery.
    func editorClosed() {
        editorIsClosed = true
        cancelRendering()
        let queued = recoveryQueue.map(\.operationID)
        recoveryQueue = []
        if !queued.isEmpty { Task { [store] in for id in queued { await store.release(operationID: id) } } }
        guard let result else { return }
        if result.isUnsaved {
            Task { [store] in await store.release(operationID: result.artifact.operationID) }
        } else {
            cleanUpIfResolved()
        }
    }

    /// Removes a saved result when `ExportCleanupRule` allows it; while the share sheet still has the file the cleanup
    /// waits for its completion. A result that is not confirmed saved is never touched here.
    private func cleanUpIfResolved() {
        guard let result else { return }
        if ExportCleanupRule.mayRemoveWithoutAsking(photos: result.photos, isShared: sharingURL != nil, isSaving: isSaving) {
            remove(result)
        } else if result.photos == .saved, sharingURL != nil {
            cleanupAfterShare = true
        }
    }

    /// Removes the retained result after an explicit user decision (or, for a saved result, when it is replaced by a
    /// new export). Never while the share sheet or a Photos save still needs the file.
    private func discardResult() {
        guard let result, ExportCleanupRule.mayRemoveOnUserDiscard(isShared: sharingURL != nil, isSaving: isSaving) else { return }
        remove(result)
    }

    private func remove(_ result: ExportResult) {
        self.result = nil
        isRecovered = false
        cleanupAfterShare = false
        let id = result.artifact.operationID
        Task { [store] in await store.discard(operationID: id) }
    }

    // MARK: Auto-Lock

    private func disableIdleTimer() {
        guard let idleTimer, previousIdleTimerDisabled == nil else { return }
        previousIdleTimerDisabled = idleTimer.isIdleTimerDisabled
        idleTimer.isIdleTimerDisabled = true
    }

    private func restoreIdleTimer() {
        guard let idleTimer, let previous = previousIdleTimerDisabled else { return }
        idleTimer.isIdleTimerDisabled = previous
        previousIdleTimerDisabled = nil
    }
}
