import AVFoundation
import SwiftData
import XCTest
@testable import Mellow

/// Phase 7 Trim edit mode (B layout, owner decisions 2026-12-15): `편집` opens one Clip's draft; `완료` commits once
/// through the gated edit path as one `.trim` history entry; `취소` discards the whole draft; `삭제` is offered only
/// without a draft; an unavailable Clip offers only `삭제`; nothing else in the Editor mutates while it is open.
@MainActor
final class ClipTrimEditorTests: XCTestCase {
    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    /// The nine-clip device validation fixture (32.462 s).
    nonisolated private static let nineClips: [Int64] = [2260, 2399, 1800, 2399, 2260, 1800, 2399, 2260, 1900]

    private func makeProject(_ durations: [Int64] = nineClips) throws -> VlogProject {
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), sortOrder: index)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func makeEditor(_ project: VlogProject, repository: (any ProjectRepository)? = nil, availability: (any ClipAvailabilityChecking)? = nil,
                            trimMedia: (any ClipTrimMediaProviding)? = nil,
                            thumbnails: FakeClipThumbnailProvider = FakeClipThumbnailProvider()) throws -> (ProjectEditorModel, FailableProjectRepository) {
        let failable = FailableProjectRepository(inner: repository)
        try failable.create(project)
        let model = ProjectEditorModel(project: project, repository: failable, thumbnails: thumbnails, availability: availability, trimMedia: trimMedia)
        return (model, failable)
    }

    // MARK: - The regression example

    func testTrimClipFiveFromHalfSecondToThreePointTwoCommitsOnce() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        XCTAssertEqual(ClipDurationText.string(model.totalDuration), L("%.1fs", 32.5))
        let fifth = project.clips[4].id
        model.select(fifth)
        XCTAssertTrue(model.beginEditing())
        XCTAssertEqual(model.editSession?.clipID, fifth)
        XCTAssertFalse(model.editSession?.hasChanges ?? true)

        model.moveTrimStart(toSeconds: 0.5)
        model.moveTrimEnd(toSeconds: 3.2)
        let selection = try XCTUnwrap(model.editSession?.selection)
        XCTAssertTrue(selection.start.isSameTime(as: time(300)))
        XCTAssertTrue(selection.end.isSameTime(as: time(1920)))
        XCTAssertEqual(ClipDurationText.string(selection.duration), L("%.1fs", 2.7))
        XCTAssertEqual(model.project, project, "the draft is not the project")
        XCTAssertEqual(repository.updateCount, 0)

        let updatesBefore = repository.updateCount
        let committed = await model.commitEditing()
        XCTAssertTrue(committed)
        XCTAssertNil(model.editSession, "완료 closes the edit mode")
        XCTAssertEqual(repository.updateCount, updatesBefore + 1, "one commit")
        let clip = try XCTUnwrap(model.project.clips.first { $0.id == fifth })
        XCTAssertTrue(clip.trimStart.isSameTime(as: time(300)))
        XCTAssertTrue(clip.trimDuration.isSameTime(as: time(1620)))
        XCTAssertEqual(clip.editableEnd, time(2260), "original end recorded")
        XCTAssertTrue(model.totalDuration.isSameTime(as: time(18837)), "31.395 s")
        XCTAssertEqual(ClipDurationText.string(model.totalDuration), L("%.1fs", 31.4))
        XCTAssertEqual(model.orderedClips.map(\.id), project.clips.map(\.id), "identity and order unchanged")
        XCTAssertEqual(model.selectedClipID, fifth)
        XCTAssertEqual(model.undoTarget, .trim)
        XCTAssertEqual(try repository.project(id: project.id)?.clips.first { $0.id == fifth }, clip, "persisted as published")
    }

    // MARK: - Cancel, unchanged commit

    func testCancelDiscardsTheWholeDraftAndWritesNothing() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.select(project.clips[2].id)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 1)
        model.moveTrimEnd(toSeconds: 2)
        XCTAssertTrue(model.editSession?.hasChanges == true)
        model.cancelEditing()
        XCTAssertNil(model.editSession)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
        // Reopening starts from the committed range, not the discarded draft.
        model.beginEditing()
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: .zero) == true)
    }

    func testUnchangedDoneClosesWithoutSaveOrHistory() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimEnd(toSeconds: 1)
        model.moveTrimEnd(toSeconds: 9)    // back to the original end
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        let closed = await model.commitEditing()
        XCTAssertTrue(closed)
        XCTAssertNil(model.editSession)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
    }

    // MARK: - Save failure

    func testSaveFailureKeepsTheDraftOpenAndThePriorProject() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        repository.updateFails = true
        let committed = await model.commitEditing()
        XCTAssertFalse(committed)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(model.project, project, "nothing published")
        XCTAssertNotNil(model.editSession, "the draft stays for another try or 취소")
        XCTAssertTrue(model.editSession?.hasChanges == true)
        XCTAssertFalse(model.canUndo)
        // Second try succeeds.
        repository.updateFails = false
        model.editorMessage = nil
        let retried = await model.commitEditing()
        XCTAssertTrue(retried)
        XCTAssertTrue(model.project.clips[0].trimStart.isSameTime(as: time(300)))
    }

    func testContradictoryVerificationLocksAndClosesTheEditMode() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        // The row reads back in its PRIOR state although the save returned.
        repository.stateObservationOverride = { _, observed in
            var projects = observed.projects
            projects[project.id] = .present(project)
            return PersistedStateObservation(projects: projects, createdIdentityHolders: observed.createdIdentityHolders)
        }
        let committed = await model.commitEditing()
        XCTAssertFalse(committed)
        XCTAssertNotNil(model.reconciliation, "an unverifiable save locks the Editor")
        XCTAssertNil(model.editSession)
    }

    // MARK: - Undo / Redo

    func testUndoAndRedoRestoreOneConfirmedTrimEach() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        let first = project.clips[0].id
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        _ = await model.commitEditing()
        model.beginEditing()
        model.moveTrimEnd(toSeconds: 2)
        _ = await model.commitEditing()
        XCTAssertTrue(model.project.clips[0].trimDuration.isSameTime(as: time(900)))

        XCTAssertEqual(model.undoTarget, .trim)
        _ = await model.undo()
        XCTAssertTrue(model.project.clips[0].trimStart.isSameTime(as: time(300)))
        XCTAssertTrue(model.project.clips[0].trimDuration.isSameTime(as: time(1500)))
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0].trimStart, .zero)
        XCTAssertTrue(model.project.clips[0].trimDuration.isSameTime(as: time(1800)))
        XCTAssertEqual(model.project.clips[0].id, first)
        XCTAssertFalse(model.canUndo)
        _ = await model.redo()
        _ = await model.redo()
        XCTAssertTrue(model.project.clips[0].trimDuration.isSameTime(as: time(900)))
        XCTAssertEqual(try repository.project(id: project.id)?.clips[0], model.project.clips[0])
        // The recorded end survives undo of the first Trim? The restored state is the exact earlier one.
        _ = await model.undo(); _ = await model.undo()
        XCTAssertNil(model.project.clips[0].editableEnd, "Undo restores the exact pre-Trim Clip")
    }

    // MARK: - Relaunch / re-trim

    func testReTrimAfterRelaunchKeepsTheOriginalRangeAndExcludesPadding() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trim-editor-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let id = UUID()
        // Normalized import: working file 1920/600 (1/30 s padding), accepted 1900/600.
        let clip = try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/n.mov"),
                                sourceDuration: time(1920), trimDuration: time(1900), sortOrder: 0)
        let project = try VlogProject(id: id, orientation: .portrait9x16, clips: [clip])
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
            let (model, _) = try makeEditor(project, repository: swiftData)
            model.beginEditing()
            model.moveTrimStart(toSeconds: 1)
            model.moveTrimEnd(toSeconds: 2)
            let committed = await model.commitEditing()
            XCTAssertTrue(committed)
        }
        let reopenedContainer = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let reopened = SwiftDataProjectRepository(modelContext: reopenedContainer.mainContext)
        let loaded = try XCTUnwrap(try reopened.project(id: id))
        let model = ProjectEditorModel(project: loaded, repository: reopened, thumbnails: FakeClipThumbnailProvider())
        model.beginEditing()
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: time(600)) == true)
        XCTAssertTrue(model.editSession?.grid?.editableEnd.isSameTime(as: time(1900)) == true)
        model.moveTrimStart(toSeconds: 0)
        model.moveTrimEnd(toSeconds: 99)
        XCTAssertTrue(model.editSession?.selection?.end.isSameTime(as: time(1900)) == true, "never the 1920/600 padding")
        let committed = await model.commitEditing()
        XCTAssertTrue(committed)
        XCTAssertTrue(model.project.clips[0].trimDuration.isSameTime(as: time(1900)))
        XCTAssertEqual(model.project.clips[0].sourceDuration, time(1920))
    }

    // MARK: - Mixed 24 / 30 fps

    func testTwentyFourFpsClipUsesItsOwnGridNextToThirtyFpsClips() async throws {
        let project = try makeProject()
        let media = ScriptedTrimMedia(frameDurations: [project.clips[8].id: time(25)])
        let (model, _) = try makeEditor(project, trimMedia: media)
        model.select(project.clips[8].id)
        model.beginEditing()
        try await waitFor { model.editSession?.grid != nil }
        XCTAssertEqual(model.editSession?.grid?.frameDuration, time(25))
        model.moveTrimStart(toSeconds: 0.51)
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: time(300)) == true, "frame 12 of 24 fps")
        model.moveTrimStart(toSeconds: 0.53)
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: time(325)) == true, "frame 13 = 0.5417 s")
        _ = await model.commitEditing()
        XCTAssertTrue(model.project.clips[8].trimStart.isSameTime(as: time(325)))
        XCTAssertTrue(model.project.clips[8].trimDuration.isSameTime(as: time(1575)))

        model.select(project.clips[7].id)
        model.beginEditing()
        try await waitFor { model.editSession?.grid != nil }
        XCTAssertEqual(model.editSession?.grid?.frameDuration, time(1, 30), "the 30 fps Clip keeps the 30 fps grid")
    }

    func testStaleGridFromAnEarlierSessionIsDropped() async throws {
        let project = try makeProject([1800, 1200])
        let (model, _) = try makeEditor(project, trimMedia: ScriptedTrimMedia())
        model.beginEditing()
        let firstSession = try XCTUnwrap(model.editSession?.id)
        model.cancelEditing()
        model.beginEditing()
        model.applyTrimGrid(try ClipTrimGrid(frameDuration: time(25), editableEnd: time(1800)), sessionID: firstSession)
        XCTAssertNotEqual(model.editSession?.grid?.frameDuration, time(25))
    }

    func testUnreadableFrameTimingDisablesTheHandlesButNotCancel() async throws {
        let project = try makeProject([1800, 1200])
        let (model, _) = try makeEditor(project, trimMedia: ScriptedTrimMedia(failing: true))
        model.beginEditing()
        try await waitFor { model.editSession?.gridFailed == true }
        XCTAssertFalse(model.canAdjustTrim)
        model.moveTrimStart(toSeconds: 0.5)
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        XCTAssertTrue(model.canCancelEditing)
        XCTAssertTrue(model.canDeleteEditingClip)
    }

    // MARK: - Unavailable Clip and Delete

    func testUnavailableClipOffersOnlyDelete() async throws {
        let project = try makeProject([1800, 1200])
        let missing = project.clips[1].id
        let (model, repository) = try makeEditor(project, availability: FakeClipAvailabilityChecker(unavailableClipIDs: [missing]))
        await model.refreshAvailability()
        model.select(missing)
        XCTAssertTrue(model.canBeginEditing)
        XCTAssertTrue(model.beginEditing())
        XCTAssertTrue(model.editSession?.isClipUnavailable == true)
        XCTAssertFalse(model.canAdjustTrim)
        XCTAssertFalse(model.canCommitEditing, "완료 disabled")
        XCTAssertTrue(model.canDeleteEditingClip)
        let deleted = await model.deleteEditingClip()
        XCTAssertTrue(deleted)
        XCTAssertNil(model.editSession)
        XCTAssertEqual(model.project.clips.map(\.id), [project.clips[0].id])
        XCTAssertEqual(model.undoTarget, .delete)
        XCTAssertEqual(repository.updateCount, 1)
    }

    func testDeleteIsDisabledWhileTheDraftHasChanges() async throws {
        let project = try makeProject([1800, 1200])
        let (model, _) = try makeEditor(project)
        model.beginEditing()
        XCTAssertTrue(model.canDeleteEditingClip)
        model.moveTrimStart(toSeconds: 0.5)
        XCTAssertFalse(model.canDeleteEditingClip)
        let deleted = await model.deleteEditingClip()
        XCTAssertFalse(deleted)
        XCTAssertEqual(model.project, project)
        model.moveTrimStart(toSeconds: 0)
        XCTAssertTrue(model.canDeleteEditingClip, "back to the committed range: no draft")
    }

    func testEditModeBlocksEveryOtherEditorMutation() async throws {
        let project = try makeProject([1800, 1200, 600])
        let (model, _) = try makeEditor(project)
        _ = await model.deleteClip(id: project.clips[2].id)
        XCTAssertTrue(model.canUndo)
        model.beginEditing()
        XCTAssertFalse(model.canUndo)
        XCTAssertFalse(model.canRedo)
        XCTAssertFalse(model.canBeginEditing)
        XCTAssertFalse(model.canDeleteSelectedClip)
        XCTAssertFalse(model.beginReorder(clipID: project.clips[1].id))
        model.select(project.clips[1].id)
        XCTAssertEqual(model.selectedClipID, project.clips[0].id, "selection stays on the edited Clip")
        XCTAssertTrue(model.holdsPreviewPlayback)
        let undone = await model.undo()
        XCTAssertFalse(undone)
    }

    // MARK: - Thumbnails

    func testTrimInvalidatesOnlyTheChangedClipsThumbnail() async throws {
        let project = try makeProject([1800, 1200])
        let provider = FakeClipThumbnailProvider()
        let (model, _) = try makeEditor(project, thumbnails: provider)
        await model.loadThumbnails(displayScale: 2)
        guard case .ready = model.thumbnail(for: project.clips[0].id), case .ready = model.thumbnail(for: project.clips[1].id) else {
            return XCTFail("both thumbnails ready")
        }
        let identityBefore = model.thumbnailLoadIdentity
        model.beginEditing()
        model.moveTrimStart(toSeconds: 1)
        _ = await model.commitEditing()
        XCTAssertEqual(model.thumbnail(for: project.clips[0].id), .loading, "the trimmed Clip's old frame is gone")
        if case .ready = model.thumbnail(for: project.clips[1].id) {} else { XCTFail("the other Clip keeps its thumbnail") }
        XCTAssertNotEqual(model.thumbnailLoadIdentity, identityBefore, "the view's load task re-runs")
        await model.loadThumbnails(displayScale: 2)
        let requests = await provider.requests
        let last = try XCTUnwrap(requests.last { $0.clipID == project.clips[0].id })
        XCTAssertTrue(last.trimStart.isSameTime(as: time(600)))
        if case .ready = model.thumbnail(for: project.clips[0].id) {} else { XCTFail("reloaded for the new range") }
    }

    // MARK: - Helpers

    private func waitFor(_ condition: @escaping () -> Bool, timeout: TimeInterval = 2) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { return XCTFail("condition not met in time") }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}

/// Trim media with per-Clip frame durations (default 1/30) and no filmstrip.
struct ScriptedTrimMedia: ClipTrimMediaProviding {
    var frameDurations: [UUID: MediaTime] = [:]
    var failing = false

    func frameDuration(for clip: VlogClip) async throws -> MediaTime {
        if failing { throw ClipTrimMediaError.noVideoTrack }
        if let duration = frameDurations[clip.id] { return duration }
        return try MediaTime(value: 1, timescale: 30)
    }

    func filmstrip(for clip: VlogClip, through end: MediaTime, count: Int, maximumPixelSize: ClipThumbnailPixelSize) async throws -> [CGImage] { [] }

    /// Framing: per-Clip presentation sizes (default 1080 × 1920); `failing` fails these too.
    var presentationSizes: [UUID: CGSize] = [:]

    func presentationSize(for clip: VlogClip) async throws -> CGSize {
        if failing { throw ClipTrimMediaError.noVideoTrack }
        return presentationSizes[clip.id] ?? CGSize(width: 1080, height: 1920)
    }

    func frame(for clip: VlogClip, at time: CMTime, maximumPixelSize: ClipThumbnailPixelSize) async throws -> CGImage {
        guard !failing, let image = SyntheticFramingFrame.image(size: try await presentationSize(for: clip), maximumPixelSize: maximumPixelSize) else {
            throw ClipTrimMediaError.generationFailed
        }
        return image
    }
}
