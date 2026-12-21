import XCTest
@testable import Mellow

/// Phase 9 milestone 3: the export state machine (ADR-025 / ADR-060 / ADR-061) with a scripted renderer, a scripted
/// add-only Photos boundary and a fake Auto-Lock switch. The store is real (temporary directory).
@MainActor
final class ExportFlowModelTests: XCTestCase {
    private var root: URL!
    private var store: ExportArtifactStore!
    private let projectID = UUID()

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ExportFlow-\(UUID().uuidString)", isDirectory: true)
        store = ExportArtifactStore(root: root)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Helpers

    private func project(volume: Int = 100, clips count: Int = 2) throws -> VlogProject {
        let duration = try MediaTime(value: 1200, timescale: 600)
        let clipIDs = (0..<count).map { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", $0 + 1))! }
        let clips = try (0..<count).map { index in
            try VlogClip(id: clipIDs[index], projectID: projectID, sourceKind: .recorded,
                         mediaRelativePath: try RelativeMediaPath("Projects/\(projectID.uuidString)/Media/\(clipIDs[index].uuidString).mov"),
                         sourceDuration: duration, trimDuration: duration, audioVolume: index == 0 ? volume : 100, sortOrder: index)
        }
        return try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)
    }

    private func model(renderer: FakeExportRenderer? = nil, photos: FakeExportPhotosSaver? = nil,
                       idle: FakeIdleTimer? = nil) -> (ExportFlowModel, FakeExportRenderer, FakeExportPhotosSaver, FakeIdleTimer) {
        let renderer = renderer ?? FakeExportRenderer(store: store)
        let photos = photos ?? FakeExportPhotosSaver()
        let idle = idle ?? FakeIdleTimer()
        return (ExportFlowModel(store: store, renderer: renderer, photos: photos, idleTimer: idle), renderer, photos, idle)
    }

    private func operationDirectories() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).sorted()
    }

    private func manifestPhotos(_ id: UUID) async -> ExportPhotosRecord? {
        await store.artifact(operationID: id)?.manifest.photos
    }

    private func waitUntil(_ condition: @autoclosure () -> Bool, timeout: Duration = .seconds(5)) async {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while !condition(), ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(5)) }
    }

    // MARK: Save

    func testSaveRendersThenCopiesToPhotosAndShowsSaved() async throws {
        let (flow, renderer, photos, idle) = model()
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        XCTAssertEqual(flow.stage, .preparing)
        XCTAssertTrue(idle.isIdleTimerDisabled, "Auto-Lock is off while rendering")
        await flow.settle()
        XCTAssertEqual(flow.stage, .result)
        let result = try XCTUnwrap(flow.result)
        XCTAssertEqual(result.photos, .saved)
        XCTAssertEqual(renderer.renderCount, 1)
        XCTAssertEqual(photos.savedURLs, [result.artifact.fileURL])
        XCTAssertEqual(photos.fileExistedAfterSave, [true], "the export file is never moved")
        XCTAssertTrue(FileManager.default.fileExists(atPath: result.artifact.fileURL.path))
        let recorded = await manifestPhotos(result.artifact.operationID)
        XCTAssertEqual(recorded, .saved)
        XCTAssertFalse(idle.isIdleTimerDisabled, "restored after success")
    }

    func testIdleTimerRestoresThePreviousValueOnEveryPath() async throws {
        // Success with Auto-Lock already disabled by someone else: stays disabled.
        let (a, _, _, idleA) = model(idle: FakeIdleTimer(true))
        a.start(.share, project: try project(), availability: [:])
        await a.settle()
        XCTAssertTrue(idleA.isIdleTimerDisabled)
        // Failure.
        let failing = FakeExportRenderer(store: store, outcomes: [.failure(.renderFailed)])
        let (b, _, _, idleB) = model(renderer: failing)
        b.start(.saveToPhotos, project: try project(), availability: [:])
        await b.settle()
        XCTAssertFalse(idleB.isIdleTimerDisabled)
        // Cancel and background.
        for background in [false, true] {
            let slow = FakeExportRenderer(store: store, steps: 50, stepDelay: .milliseconds(20))
            let (c, _, _, idleC) = model(renderer: slow)
            c.start(.saveToPhotos, project: try project(), availability: [:])
            XCTAssertTrue(idleC.isIdleTimerDisabled)
            if background { c.appDidEnterBackground() } else { c.cancelRendering() }
            await c.settle()
            XCTAssertFalse(idleC.isIdleTimerDisabled, background ? "background" : "cancel")
        }
    }

    func testRenderFailureIsTypedAndLeavesNothing() async throws {
        let (flow, _, photos, _) = model(renderer: FakeExportRenderer(store: store, outcomes: [.failure(.musicUnavailable)]))
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertEqual(flow.failure, .musicUnavailable)
        XCTAssertEqual(flow.stage, .idle)
        XCTAssertNil(flow.result)
        XCTAssertTrue(photos.savedURLs.isEmpty)
        XCTAssertEqual(operationDirectories(), [])
    }

    func testCancelAndBackgroundStopTheRenderWithoutAFailureMessage() async throws {
        for background in [false, true] {
            let slow = FakeExportRenderer(store: store, steps: 50, stepDelay: .milliseconds(20))
            let (flow, _, photos, _) = model(renderer: slow)
            flow.start(.saveToPhotos, project: try project(), availability: [:])
            await waitUntil(flow.stage != .preparing)
            guard case .making(let progress) = flow.stage else { return XCTFail("expected real progress, got \(flow.stage)") }
            XCTAssertGreaterThan(progress, 0)
            if background { flow.appDidEnterBackground() } else { flow.cancelRendering() }
            await flow.settle()
            XCTAssertEqual(flow.stage, .idle)
            XCTAssertNil(flow.failure, "cancel is not a failure")
            XCTAssertNil(flow.result)
            XCTAssertTrue(photos.savedURLs.isEmpty)
            XCTAssertEqual(operationDirectories(), [])
        }
    }

    func testBlockedProjectStartsNothing() async throws {
        let (flow, renderer, _, idle) = model()
        flow.start(.saveToPhotos, project: try VlogProject(id: projectID, orientation: .portrait9x16), availability: [:])
        XCTAssertEqual(flow.failure, .blocked(.empty))
        let project = try project()
        flow.start(.share, project: project, availability: [project.clips[1].id: .unavailable(.mediaMissing)])
        XCTAssertEqual(flow.failure, .blocked(.unavailableClips))
        XCTAssertEqual(flow.stage, .idle)
        XCTAssertEqual(renderer.renderCount, 0)
        XCTAssertFalse(idle.isIdleTimerDisabled)
    }

    // MARK: Photos failure, retry, permission

    func testPhotosFailureKeepsTheResultAndRetryDoesNotRerender() async throws {
        let (flow, renderer, photos, _) = model(photos: FakeExportPhotosSaver(outcomes: [.failure, .success]))
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertEqual(flow.stage, .result)
        XCTAssertEqual(flow.result?.photos, .failed(.failed))
        let id = try XCTUnwrap(flow.result?.artifact.operationID)
        let recordedFailure = await manifestPhotos(id)
        XCTAssertEqual(recordedFailure, .saveFailed)
        flow.retrySave()
        await flow.settle()
        XCTAssertEqual(flow.result?.photos, .saved)
        XCTAssertEqual(renderer.renderCount, 1, "Photos failure never re-renders")
        XCTAssertEqual(photos.savedURLs.count, 1)
    }

    func testPermissionIsAskedOnlyWhenSavingAndDenialKeepsTheResult() async throws {
        let photos = FakeExportPhotosSaver(authorization: .notDetermined, accessAnswer: .denied)
        let (flow, _, _, _) = model(photos: photos)
        flow.start(.share, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertEqual(photos.accessRequests, 0, "sharing needs no Photos permission")
        XCTAssertNotNil(flow.sharingURL)
        flow.shareEnded()
        XCTAssertNil(flow.sharingURL)
        XCTAssertEqual(flow.stage, .idle)
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertEqual(photos.accessRequests, 1)
        XCTAssertEqual(flow.result?.photos, .failed(.notAuthorized))
        XCTAssertEqual(flow.stage, .result)
        XCTAssertNotNil(flow.result, "the result stays for Share and a later Save")
    }

    func testSameResultIsReusedAndResaveNeedsConfirmation() async throws {
        let (flow, renderer, photos, _) = model()
        let project = try project()
        flow.start(.saveToPhotos, project: project, availability: [:])
        await flow.settle()
        flow.closeResultPanel()
        flow.start(.saveToPhotos, project: project, availability: [:])
        XCTAssertEqual(flow.confirmation, .resave)
        flow.dismissConfirmation()
        XCTAssertEqual(photos.savedURLs.count, 1)
        flow.start(.saveToPhotos, project: project, availability: [:])
        flow.confirm(.resave)
        await flow.settle()
        XCTAssertEqual(photos.savedURLs.count, 2)
        flow.closeResultPanel()
        flow.start(.share, project: project, availability: [:])
        XCTAssertEqual(flow.sharingURL, flow.result?.artifact.fileURL)
        XCTAssertEqual(renderer.renderCount, 1, "the same result is never re-rendered")
    }

    // MARK: Invalidation, done, leave

    func testEditedProjectAsksBeforeReplacingAnUnsavedResult() async throws {
        let (flow, renderer, _, _) = model()
        flow.start(.share, project: try project(), availability: [:])
        await flow.settle()
        flow.shareEnded()
        let first = try XCTUnwrap(flow.result?.artifact)
        let edited = try project(volume: 40)
        flow.start(.share, project: edited, availability: [:])
        XCTAssertEqual(flow.confirmation, .discardForNewExport(.share))
        flow.dismissConfirmation()
        XCTAssertEqual(flow.result?.artifact, first, "cancel keeps the result")
        XCTAssertEqual(renderer.renderCount, 1)
        flow.start(.share, project: edited, availability: [:])
        flow.confirm(.discardForNewExport(.share))
        await flow.settle()
        await waitUntil(self.operationDirectories() == [flow.result?.artifact.operationID.uuidString ?? ""])
        XCTAssertEqual(renderer.renderCount, 2)
        XCTAssertNotEqual(flow.result?.artifact.operationID, first.operationID)
        XCTAssertEqual(renderer.snapshots.last?.levels.clipVolumes[edited.clips[0].id], 40, "a fresh snapshot of the edited state")
        XCTAssertEqual(operationDirectories(), [try XCTUnwrap(flow.result?.artifact.operationID.uuidString)])
    }

    func testEditedProjectReplacesASavedResultWithoutAsking() async throws {
        let (flow, renderer, _, _) = model()
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        flow.closeResultPanel()
        flow.start(.saveToPhotos, project: try project(volume: 30), availability: [:])
        XCTAssertNil(flow.confirmation)
        await flow.settle()
        XCTAssertEqual(renderer.renderCount, 2)
        await waitUntil(self.operationDirectories().count == 1)
        XCTAssertEqual(operationDirectories().count, 1)
    }

    func testDoneOnUnsavedAsksAndDoneOnSavedCleansUp() async throws {
        let (unsaved, _, _, _) = model(photos: FakeExportPhotosSaver(outcomes: [.failure]))
        unsaved.start(.saveToPhotos, project: try project(), availability: [:])
        await unsaved.settle()
        unsaved.done()
        XCTAssertEqual(unsaved.confirmation, .discardOnDone)
        unsaved.dismissConfirmation()
        XCTAssertEqual(unsaved.stage, .result)
        XCTAssertNotNil(unsaved.result)
        XCTAssertEqual(operationDirectories().count, 1)
        unsaved.done()
        unsaved.confirm(.discardOnDone)
        XCTAssertNil(unsaved.result)
        XCTAssertEqual(unsaved.stage, .idle)
        await waitUntil(self.operationDirectories().isEmpty)
        XCTAssertEqual(operationDirectories(), [])

        let (saved, _, _, _) = model()
        saved.start(.saveToPhotos, project: try project(), availability: [:])
        await saved.settle()
        saved.done()
        XCTAssertNil(saved.confirmation)
        XCTAssertNil(saved.result)
        await waitUntil(self.operationDirectories().isEmpty)
        XCTAssertEqual(operationDirectories(), [])
    }

    func testLeavingWithAnUnsavedResultAsksAndEditorCloseNeverDeletesIt() async throws {
        let (flow, _, _, _) = model()
        XCTAssertTrue(flow.requestLeave(), "nothing to lose")
        flow.start(.share, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertFalse(flow.requestLeave(), "the share sheet is an active consumer")
        flow.shareEnded()
        XCTAssertFalse(flow.requestLeave())
        XCTAssertEqual(flow.confirmation, .discardOnLeave)
        flow.dismissConfirmation()
        // Closed some other way (e.g. reconciliation): the unsaved result is kept on disk.
        flow.editorClosed()
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(operationDirectories().count, 1)
        XCTAssertNotNil(flow.result)
        // Confirmed leave removes it.
        flow.confirm(.discardOnLeave)
        await waitUntil(self.operationDirectories().isEmpty)
        XCTAssertEqual(operationDirectories(), [])
    }

    func testEditorCloseCleansUpASavedResult() async throws {
        let (flow, _, _, _) = model()
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertTrue(flow.requestLeave())
        flow.editorClosed()
        await waitUntil(self.operationDirectories().isEmpty)
        XCTAssertEqual(operationDirectories(), [])
    }

    // MARK: Relaunch

    func testRelaunchRestoresAnUnknownSaveOutcomeAndNeverRetriesSilently() async throws {
        let project = try project()
        // A previous process rendered, requested the Photos save and ended before the outcome.
        let earlier = FakeExportRenderer(store: store)
        let artifact = try await earlier.render(try ExportSnapshot.make(project: project, availability: [:]), progress: { _ in })
        _ = try await store.setPhotos(.saveRequested, operationID: artifact.operationID)

        let relaunchedStore = ExportArtifactStore(root: root)
        _ = await relaunchedStore.sweep()
        let photos = FakeExportPhotosSaver()
        let renderer = FakeExportRenderer(store: relaunchedStore)
        let flow = ExportFlowModel(store: relaunchedStore, renderer: renderer, photos: photos, idleTimer: FakeIdleTimer())
        await flow.restore()
        XCTAssertEqual(flow.result?.photos, .uncertain)
        XCTAssertEqual(flow.stage, .result, "offered for recovery")
        XCTAssertTrue(flow.isRecovered)
        flow.start(.saveToPhotos, project: project, availability: [:])
        XCTAssertEqual(flow.confirmation, .retryUncertain)
        XCTAssertTrue(photos.savedURLs.isEmpty, "no automatic retry")
        flow.confirm(.retryUncertain)
        await flow.settle()
        XCTAssertEqual(flow.result?.photos, .saved)
        XCTAssertEqual(renderer.renderCount, 0, "the same result is reused")
        XCTAssertEqual(photos.savedURLs, [artifact.fileURL])
    }

    func testRelaunchedDifferentResultIsOfferedForDiscard() async throws {
        let earlier = FakeExportRenderer(store: store)
        _ = try await earlier.render(try ExportSnapshot.make(project: try project(), availability: [:]), progress: { _ in })
        let (flow, renderer, _, _) = model()
        await flow.restore()
        XCTAssertEqual(flow.result?.photos, .notSaved)
        flow.start(.saveToPhotos, project: try project(volume: 10), availability: [:])
        XCTAssertEqual(flow.confirmation, .discardForNewExport(.saveToPhotos))
        XCTAssertEqual(renderer.renderCount, 0)
    }

    // MARK: Cleanup rule (owner-approved 2026-12-21)

    func testCleanupRuleAllowsOnlyAConfirmedSaveThatNothingStillUses() {
        let rule = ExportCleanupRule.self
        XCTAssertTrue(rule.mayRemoveWithoutAsking(photos: .saved, isShared: false, isSaving: false))
        XCTAssertFalse(rule.mayRemoveWithoutAsking(photos: .saved, isShared: true, isSaving: false), "share sheet still has the file")
        XCTAssertFalse(rule.mayRemoveWithoutAsking(photos: .saved, isShared: false, isSaving: true), "a save is in flight")
        for status: ExportPhotosStatus in [.notSaved, .failed(.failed), .failed(.notAuthorized), .uncertain] {
            XCTAssertFalse(rule.mayRemoveWithoutAsking(photos: status, isShared: false, isSaving: false), "\(status)")
        }
        XCTAssertTrue(rule.mayRemoveOnUserDiscard(isShared: false, isSaving: false))
        XCTAssertFalse(rule.mayRemoveOnUserDiscard(isShared: true, isSaving: false))
        XCTAssertFalse(rule.mayRemoveOnUserDiscard(isShared: false, isSaving: true))
    }

    func testSavedResultWaitsForTheShareSheetBeforeCleanup() async throws {
        let (flow, _, _, _) = model()
        flow.start(.saveToPhotos, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertEqual(flow.result?.photos, .saved)
        let file = try XCTUnwrap(flow.result?.artifact.fileURL)
        flow.shareResult()
        XCTAssertEqual(flow.sharingURL, file)
        // `완료` while the share sheet is still up (its completion has not fired): the file stays.
        flow.done()
        flow.editorClosed()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "the share sheet still needs the file")
        XCTAssertEqual(operationDirectories().count, 1)
        // The share completion fires: now nothing needs it.
        flow.shareEnded()
        await waitUntil(self.operationDirectories().isEmpty)
        XCTAssertEqual(operationDirectories(), [])
        XCTAssertNil(flow.result)
    }

    func testSharingAnUnsavedResultNeverCleansItUp() async throws {
        let (flow, _, _, _) = model()
        flow.start(.share, project: try project(), availability: [:])
        await flow.settle()
        XCTAssertNotNil(flow.sharingURL)
        flow.shareEnded()
        flow.editorClosed()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(operationDirectories().count, 1, "shared but not saved: kept for recovery")
    }

    func testFailedOrUncertainSaveNeverCausesDeletion() async throws {
        // Failed save, then the Editor closes: kept.
        let (failed, _, _, _) = model(photos: FakeExportPhotosSaver(outcomes: [.failure]))
        failed.start(.saveToPhotos, project: try project(), availability: [:])
        await failed.settle()
        XCTAssertEqual(failed.result?.photos, .failed(.failed))
        failed.done()
        XCTAssertEqual(failed.confirmation, .discardOnDone, "only an explicit discard removes it")
        failed.dismissConfirmation()
        failed.editorClosed()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(operationDirectories().count, 1)

        // Uncertain outcome restored after a relaunch: never treated as saved, never removed without asking.
        let id = try XCTUnwrap(failed.result?.artifact.operationID)
        _ = try await store.setPhotos(.saveRequested, operationID: id)
        let relaunched = ExportArtifactStore(root: root)
        _ = await relaunched.sweep()
        XCTAssertEqual(operationDirectories().count, 1, "the startup sweep keeps it")
        let flow = ExportFlowModel(store: relaunched, renderer: FakeExportRenderer(store: relaunched), photos: FakeExportPhotosSaver(),
                                   idleTimer: FakeIdleTimer())
        await flow.restore()
        XCTAssertEqual(flow.result?.photos, .uncertain)
        flow.done()
        XCTAssertEqual(flow.confirmation, .discardOnDone)
        flow.dismissConfirmation()
        flow.closeResultPanel()
        flow.editorClosed()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(operationDirectories().count, 1)
        let recorded = await manifestPhotos(id)
        XCTAssertEqual(recorded, .saveRequested, "never rewritten as saved")
    }

    func testManifestRecordsEstimatedAndActualSize() async throws {
        let (flow, _, _, _) = model()
        flow.start(.share, project: try project(), availability: [:])
        await flow.settle()
        let manifest = try XCTUnwrap(flow.result?.artifact.manifest)
        XCTAssertEqual(manifest.estimatedByteCount, try ExportStorageEstimator.estimatedOutputBytes(durationSeconds: 4))
        XCTAssertEqual(manifest.byteCount, 4096)
        let data = try Data(contentsOf: root.appendingPathComponent(manifest.operationID.uuidString).appendingPathComponent(ExportManifest.fileName))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(json["estimatedByteCount"])
        XCTAssertNotNil(json["byteCount"])
        // A manifest written without the field still decodes (older results stay recoverable).
        var legacy = json
        legacy.removeValue(forKey: "estimatedByteCount")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportManifest.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertNil(decoded.estimatedByteCount)
    }

    // MARK: Relaunch recovery (owner-approved 2026-12-21)

    /// Three unsaved results and one saved one from an earlier session: each unsaved one is offered in turn (save,
    /// explicit discard, later); the saved one is never offered; `나중에` removes nothing.
    func testRelaunchOffersEveryUnsavedResultInTurn() async throws {
        let earlier = FakeExportRenderer(store: store)
        var ids: [UUID] = []
        for volume in [10, 20, 30, 40] {
            let artifact = try await earlier.render(try ExportSnapshot.make(project: try project(volume: volume), availability: [:]), progress: { _ in })
            ids.append(artifact.operationID)
            // Manifest dates are stored with whole seconds: keep the four results distinct in time.
            try await Task.sleep(for: .milliseconds(1050))
        }
        _ = try await store.setPhotos(.saved, operationID: ids[0])
        _ = try await store.setPhotos(.saveFailed, operationID: ids[1])

        let relaunched = ExportArtifactStore(root: root)
        let photos = FakeExportPhotosSaver()
        let renderer = FakeExportRenderer(store: relaunched)
        let flow = ExportFlowModel(store: relaunched, renderer: renderer, photos: photos, idleTimer: FakeIdleTimer())
        await flow.restore()
        // Newest first: ids[3], ids[2], ids[1]; ids[0] is saved and not offered.
        XCTAssertEqual(flow.stage, .result)
        XCTAssertTrue(flow.isRecovered)
        XCTAssertEqual(flow.result?.artifact.operationID, ids[3])
        XCTAssertEqual(flow.result?.photos, .notSaved)
        XCTAssertEqual(flow.pendingRecoveryCount, 2)

        // 1) Save to Photos, then `완료`: saved and cleaned up; the next one is offered.
        flow.retrySave()
        await flow.settle()
        XCTAssertEqual(flow.result?.photos, .saved)
        XCTAssertEqual(photos.savedURLs.count, 1)
        flow.done()
        XCTAssertEqual(flow.result?.artifact.operationID, ids[2])
        XCTAssertEqual(flow.stage, .result)
        XCTAssertEqual(flow.pendingRecoveryCount, 1)
        await waitUntil(!self.operationDirectories().contains(ids[3].uuidString))
        XCTAssertFalse(operationDirectories().contains(ids[3].uuidString))

        // 2) Explicit discard (asks first).
        flow.done()
        XCTAssertEqual(flow.confirmation, .discardOnDone)
        flow.confirm(.discardOnDone)
        XCTAssertEqual(flow.result?.artifact.operationID, ids[1])
        XCTAssertEqual(flow.result?.photos, .failed(.failed))
        XCTAssertEqual(flow.pendingRecoveryCount, 0)
        await waitUntil(!self.operationDirectories().contains(ids[2].uuidString))
        XCTAssertFalse(operationDirectories().contains(ids[2].uuidString))

        // 3) Later: nothing removed, nothing left on screen, leaving does not ask.
        flow.postponeRecovery()
        XCTAssertNil(flow.result)
        XCTAssertEqual(flow.stage, .idle)
        XCTAssertTrue(flow.requestLeave())
        flow.editorClosed()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(operationDirectories().contains(ids[1].uuidString))
        XCTAssertTrue(operationDirectories().contains(ids[0].uuidString), "the saved one is left to the startup sweep")
        XCTAssertEqual(renderer.renderCount, 0, "recovery never re-renders")

        // The next Editor session offers the postponed one again.
        let again = ExportFlowModel(store: relaunched, renderer: renderer, photos: photos, idleTimer: FakeIdleTimer())
        await again.restore()
        XCTAssertEqual(again.result?.artifact.operationID, ids[1])
        XCTAssertTrue(again.isRecovered)
    }

    func testRecoveredResultCanBeSharedAndSwipingItAwayKeepsItForLater() async throws {
        let earlier = FakeExportRenderer(store: store)
        let artifact = try await earlier.render(try ExportSnapshot.make(project: try project(), availability: [:]), progress: { _ in })
        let (flow, _, photos, _) = model()
        await flow.restore()
        flow.shareResult()
        XCTAssertEqual(flow.sharingURL, artifact.fileURL)
        flow.postponeRecovery()
        XCTAssertNotNil(flow.result, "not while the share sheet is up")
        flow.shareEnded()
        XCTAssertTrue(photos.savedURLs.isEmpty)
        XCTAssertEqual(flow.result?.photos, .notSaved, "sharing is not saving")
        flow.closeResultPanel()
        XCTAssertNil(flow.result)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(operationDirectories(), [artifact.operationID.uuidString])
    }

    func testStoreDiscardUnresolvedRemovesOnlyUnsavedResults() async throws {
        let earlier = FakeExportRenderer(store: store)
        let saved = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 1), availability: [:]), progress: { _ in })
        _ = try await store.setPhotos(.saved, operationID: saved.operationID)
        _ = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 2), availability: [:]), progress: { _ in })
        let uncertain = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 3), availability: [:]), progress: { _ in })
        _ = try await store.setPhotos(.saveRequested, operationID: uncertain.operationID)
        let live = try await store.beginOperation()
        let removed = await store.discardUnresolved()
        XCTAssertEqual(removed, 2)
        XCTAssertEqual(Set(operationDirectories()), [saved.operationID.uuidString, live.id.uuidString])
    }

    /// ADR-061 D1: the deferred discard removes only the results the user was warned about, and only while unresolved.
    func testStoreDiscardOfWarnedIDsKeepsLaterAndSavedResults() async throws {
        let earlier = FakeExportRenderer(store: store)
        let warned = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 1), availability: [:]), progress: { _ in })
        let warnedThenSaved = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 2), availability: [:]), progress: { _ in })
        let later = try await earlier.render(try ExportSnapshot.make(project: try project(volume: 3), availability: [:]), progress: { _ in })
        _ = try await store.setPhotos(.saved, operationID: warnedThenSaved.operationID)
        let removed = await store.discardUnresolved(operationIDs: [warned.operationID, warnedThenSaved.operationID])
        XCTAssertEqual(removed, 1)
        XCTAssertEqual(Set(operationDirectories()), [warnedThenSaved.operationID.uuidString, later.operationID.uuidString])
    }
}
