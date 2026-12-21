#if DEBUG
import Foundation

/// Scripted renderer for unit tests and the seeded UI-test Editor (whose Clips have no media). It goes through the
/// real `ExportArtifactStore`, so results, manifests and cleanup are real; only the encoding is replaced by a small
/// placeholder file. Never Release.
final class FakeExportRenderer: ExportRendering, @unchecked Sendable {
    enum Outcome: Sendable {
        case success
        case failure(ExportFailure)
    }

    private let store: ExportArtifactStore
    private let lock = NSLock()
    private var outcomes: [Outcome]
    private var renderedSnapshots: [ExportSnapshot] = []
    /// Pause per progress step (0 = immediate). Cancellation is honoured between steps.
    let stepDelay: Duration
    let steps: Int

    init(store: ExportArtifactStore, outcomes: [Outcome] = [.success], steps: Int = 4, stepDelay: Duration = .zero) {
        self.store = store
        self.outcomes = outcomes
        self.steps = steps
        self.stepDelay = stepDelay
    }

    var renderCount: Int { lock.withLock { renderedSnapshots.count } }
    var snapshots: [ExportSnapshot] { lock.withLock { renderedSnapshots } }

    func render(_ snapshot: ExportSnapshot, progress: @escaping @Sendable (Double) -> Void) async throws -> ExportArtifact {
        let outcome = lock.withLock { () -> Outcome in
            renderedSnapshots.append(snapshot)
            return outcomes.count > 1 ? outcomes.removeFirst() : (outcomes.first ?? .success)
        }
        let operation = try await store.beginOperation()
        do {
            for step in 1...max(1, steps) {
                if stepDelay > .zero { try await Task.sleep(for: stepDelay) }
                try Task.checkCancellation()
                progress(Double(step) / Double(max(1, steps)))
            }
            if case .failure(let failure) = outcome { throw failure }
            try Data(repeating: 0, count: 4096).write(to: operation.outputURL)
            return try await store.commit(operation, projectID: snapshot.projectID, fingerprint: snapshot.fingerprint,
                                          durationSeconds: snapshot.durationSeconds,
                                          estimatedByteCount: try? ExportStorageEstimator.estimatedOutputBytes(durationSeconds: snapshot.durationSeconds))
        } catch {
            await store.discard(operationID: operation.id)
            throw ExportFailure(error)
        }
    }
}

/// Scripted add-only Photos boundary for export saves. Records every saved file and never touches it.
@MainActor
final class FakeExportPhotosSaver: ExportPhotosSaving {
    /// `hang` never answers (the app is ended meanwhile: the save outcome becomes unknown).
    enum Outcome { case success, failure, hang }

    var authorization: PhotosAddAuthorization
    var accessAnswer: PhotosAddAuthorization
    var outcomes: [Outcome]
    private(set) var savedURLs: [URL] = []
    private(set) var accessRequests = 0
    /// Bytes of the file at the moment of each save (it must still exist afterwards).
    private(set) var fileExistedAfterSave: [Bool] = []

    init(authorization: PhotosAddAuthorization = .authorized, accessAnswer: PhotosAddAuthorization = .authorized, outcomes: [Outcome] = [.success]) {
        self.authorization = authorization
        self.accessAnswer = accessAnswer
        self.outcomes = outcomes
    }

    func requestAccess() async -> PhotosAddAuthorization {
        accessRequests += 1
        authorization = accessAnswer
        return accessAnswer
    }

    func saveCopy(videoAt url: URL) async throws {
        guard authorization == .authorized else { throw PhotosSaveError.notAuthorized(authorization) }
        let outcome = outcomes.count > 1 ? outcomes.removeFirst() : (outcomes.first ?? .success)
        if outcome == .hang { try await Task.sleep(for: .seconds(3600)) }
        guard outcome == .success else { throw PhotosSaveError.saveFailed("fake") }
        savedURLs.append(url)
        fileExistedAfterSave.append(FileManager.default.fileExists(atPath: url.path))
    }
}

@MainActor
final class FakeIdleTimer: IdleTimerControlling {
    var isIdleTimerDisabled: Bool
    init(_ initial: Bool = false) { isIdleTimerDisabled = initial }
}
#endif
