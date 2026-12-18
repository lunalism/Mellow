import XCTest
@testable import Mellow

/// ADR-059 three-stage workflow: `영상 편집` → `소리 편집` → `최종 확인`. Navigation itself never writes; leaving
/// `소리 편집` applies its draft once; the `순서` tool commits one reorder.
@MainActor
final class EditorStageTests: XCTestCase {
    private func time(_ value: Int64) -> MediaTime { try! MediaTime(value: value, timescale: 600) }

    private func makeProject(_ durations: [Int64] = [1200, 1800, 900]) throws -> VlogProject {
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), sortOrder: index)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func makeEditor(_ project: VlogProject) throws -> (ProjectEditorModel, FailableProjectRepository) {
        let failable = FailableProjectRepository(inner: nil)
        try failable.create(project)
        return (ProjectEditorModel(project: project, repository: failable, thumbnails: FakeClipThumbnailProvider()), failable)
    }

    func testNavigatingWithoutChangesWritesNothing() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        XCTAssertEqual(model.stage, .video)
        XCTAssertTrue(model.canAdvanceFromVideo)
        XCTAssertTrue(model.advanceToSound())
        XCTAssertEqual(model.stage, .sound)
        XCTAssertNil(model.soundSession?.musicTrackID, "음악 없음 — music is optional")
        XCTAssertFalse(model.soundSession?.repeatsCurrentClip ?? true, "whole-project playback by default")
        XCTAssertFalse(model.canUndo, "Undo / Redo belong to 영상 편집")
        XCTAssertFalse(model.canBeginEditing)
        let toReview = await model.leaveSound(to: .review)
        XCTAssertTrue(toReview, "Next without choosing music")
        XCTAssertEqual(model.stage, .review)
        XCTAssertNil(model.soundSession)
        XCTAssertTrue(model.returnFromReview())
        XCTAssertEqual(model.stage, .sound)
        let toVideo = await model.leaveSound(to: .video)
        XCTAssertTrue(toVideo)
        XCTAssertEqual(model.stage, .video)
        XCTAssertEqual(repository.updateCount, 0, "navigation alone never writes")
        XCTAssertFalse(model.canUndo, "and creates no history")
        XCTAssertEqual(model.project, project)
    }

    /// `현재 클립 반복` is a playback preference of one Sound visit: it never writes, survives choosing another Clip and
    /// moving a slider (the volume goes to the selected Clip, the selection does not move), and is off again after
    /// leaving the stage either way and coming back.
    func testRepeatIsATemporaryPreferenceOfOneSoundVisit() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.advanceToSound()
        model.select(project.clips[1].id)
        model.setSoundRepeats(true)
        model.setSoundRepeats(false)
        model.setSoundRepeats(true)
        model.setSoundClipVolume(20, for: project.clips[1].id)
        model.setSoundMusicVolume(0)
        XCTAssertEqual(model.selectedClipID, project.clips[1].id, "a slider never moves the selection (the repeat target)")
        XCTAssertTrue(model.soundSession?.repeatsCurrentClip ?? false)
        model.select(project.clips[2].id)
        XCTAssertTrue(model.soundSession?.repeatsCurrentClip ?? false, "another Clip is repeated, repeat stays on")
        XCTAssertEqual(model.soundSession?.clipVolumes[project.clips[1].id], 20)
        XCTAssertEqual(repository.updateCount, 0, "repeat and draft levels write nothing")
        let toReview = await model.leaveSound(to: .review)
        XCTAssertTrue(toReview)
        XCTAssertTrue(model.returnFromReview())
        XCTAssertFalse(model.soundSession?.repeatsCurrentClip ?? true, "off again after 최종 확인")
        model.setSoundRepeats(true)
        let toVideo = await model.leaveSound(to: .video)
        XCTAssertTrue(toVideo)
        XCTAssertTrue(model.advanceToSound())
        XCTAssertFalse(model.soundSession?.repeatsCurrentClip ?? true, "off again after 영상 편집")
    }

    func testOneVisitIsOneSaveAndOneUndoStepAndSurvivesNavigation() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.advanceToSound()
        model.chooseSoundMusic("morning-light")
        XCTAssertEqual(model.soundSession?.musicVolume, 40, "the first chosen track starts at 40 %")
        model.setSoundClipVolume(30, for: project.clips[0].id)
        model.select(project.clips[1].id)
        model.setSoundClipVolume(70, for: project.clips[1].id)
        let left = await model.leaveSound(to: .video)
        XCTAssertTrue(left)
        XCTAssertEqual(repository.updateCount, 1, "every change of the visit is one save")
        XCTAssertEqual(model.undoTarget, .sound)
        XCTAssertEqual(model.undoStack.count, 1, "one undo step")

        // Back on 영상 편집: a caption-like visual edit (Trim here), then Sound again keeps everything.
        model.select(project.clips[2].id)
        XCTAssertTrue(model.beginEditing())
        model.moveTrimStart(toSeconds: 0.5)
        let trimmed = await model.commitEditing()
        XCTAssertTrue(trimmed)
        XCTAssertTrue(model.advanceToSound())
        XCTAssertEqual(model.soundSession?.musicTrackID, "morning-light", "the music is still chosen")
        XCTAssertEqual(model.soundSession?.musicVolume, 40)
        XCTAssertEqual(model.soundSession?.volume(of: project.clips[0].id), 30, "Clip 1 keeps 30 %")
        XCTAssertEqual(model.soundSession?.volume(of: project.clips[1].id), 70)
        XCTAssertEqual(model.soundSession?.volume(of: project.clips[2].id), 100, "other Clips keep theirs")
        XCTAssertLessThan(model.project.totalDuration, project.totalDuration, "the timeline the music follows changed")
        let again = await model.leaveSound(to: .review)
        XCTAssertTrue(again)
        XCTAssertEqual(repository.updateCount, 2, "an unchanged visit adds no save")
        XCTAssertEqual(model.undoStack.count, 2)

        // Undo across stages: back on 영상 편집 the Trim, then the Sound visit, are undone in order.
        XCTAssertTrue(model.returnFromReview())
        _ = await model.leaveSound(to: .video)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[2].trimDuration, project.clips[2].trimDuration)
        XCTAssertEqual(model.project.music?.trackID, "morning-light")
        _ = await model.undo()
        XCTAssertNil(model.project.music)
        XCTAssertEqual(model.project.clips.map(\.audioVolume), [100, 100, 100])
        _ = await model.redo()
        XCTAssertEqual(model.project.music?.trackID, "morning-light")
        XCTAssertEqual(model.project.clips.map(\.audioVolume), [30, 70, 100])
    }

    func testChangedBackVisitWritesNothing() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.advanceToSound()
        model.setSoundClipVolume(10, for: project.clips[0].id)
        model.chooseSoundMusic("first-train")
        model.setSoundClipVolume(100, for: project.clips[0].id)
        model.chooseSoundMusic(nil)
        let left = await model.leaveSound(to: .review)
        XCTAssertTrue(left)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
    }

    func testSaveFailureKeepsTheStageAndTheDraft() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.advanceToSound()
        model.setSoundClipVolume(20, for: project.clips[1].id)
        repository.updateFails = true
        let failed = await model.leaveSound(to: .review)
        XCTAssertFalse(failed)
        XCTAssertEqual(model.stage, .sound, "the user stays where the draft is")
        XCTAssertEqual(model.soundSession?.volume(of: project.clips[1].id), 20, "the draft is kept")
        XCTAssertNotNil(model.editorMessage, "a recoverable message")
        XCTAssertEqual(model.project, project)
        repository.updateFails = false
        model.editorMessage = nil
        let retried = await model.leaveSound(to: .review)
        XCTAssertTrue(retried)
        XCTAssertEqual(model.stage, .review)
        XCTAssertEqual(model.project.clips[1].audioVolume, 20)
    }

    func testStagesBlockOtherMutationsAndAnEmptyProjectCannotAdvance() async throws {
        let project = try makeProject([1200])
        let (model, _) = try makeEditor(project)
        model.advanceToSound()
        XCTAssertFalse(model.canAddClips)
        XCTAssertFalse(model.canDeleteSelectedClip)
        XCTAssertFalse(model.canBeginOrdering)
        _ = await model.leaveSound(to: .review)
        XCTAssertFalse(model.canAddClips, "최종 확인 shows no editing tools")
        XCTAssertFalse(model.canUndo)
        XCTAssertTrue(model.returnFromReview())
        _ = await model.leaveSound(to: .video)
        XCTAssertTrue(model.canDeleteSelectedClip)
        _ = await model.deleteSelectedClip()
        XCTAssertTrue(model.project.clips.isEmpty)
        XCTAssertFalse(model.canAdvanceFromVideo, "nothing to hear or review")
        XCTAssertFalse(model.advanceToSound())
    }

    func testOrderToolCommitsOneReorderAndVolumesFollowTheirClips() async throws {
        let project = try makeProject([600, 1200, 1800, 2400])
        let (model, repository) = try makeEditor(project)
        model.advanceToSound()
        model.setSoundClipVolume(25, for: project.clips[0].id)
        _ = await model.leaveSound(to: .video)
        XCTAssertEqual(repository.updateCount, 1)

        model.select(project.clips[0].id)
        XCTAssertTrue(model.canBeginOrdering)
        XCTAssertTrue(model.beginOrdering())
        XCTAssertFalse(model.canAdvanceFromVideo, "one tool at a time")
        XCTAssertTrue(model.holdsPreviewPlayback)
        model.moveOrderDraft(by: 1)
        model.moveOrderDraft(by: 1)
        XCTAssertEqual(model.orderDraftClips.map(\.id), [project.clips[1].id, project.clips[2].id, project.clips[0].id, project.clips[3].id])
        XCTAssertEqual(repository.updateCount, 1, "the draft writes nothing")
        model.moveOrderDraft(by: 5)
        XCTAssertEqual(model.orderDraft?.destination, 3, "clamped to the last position")
        model.setOrderDestination(2)
        let done = await model.commitOrdering()
        XCTAssertTrue(done)
        XCTAssertNil(model.orderDraft)
        XCTAssertEqual(repository.updateCount, 2, "one save")
        XCTAssertEqual(model.undoTarget, .reorder)
        XCTAssertEqual(model.project.clips[2].id, project.clips[0].id)
        XCTAssertEqual(model.project.clips[2].audioVolume, 25, "the volume follows its Clip")
        XCTAssertEqual(model.selectedClipID, project.clips[0].id)

        // Unchanged and cancelled drafts write nothing.
        model.beginOrdering()
        let unchanged = await model.commitOrdering()
        XCTAssertTrue(unchanged)
        model.beginOrdering()
        model.moveOrderDraft(by: -1)
        model.cancelOrdering()
        XCTAssertNil(model.orderDraft)
        XCTAssertEqual(repository.updateCount, 2)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips.map(\.id), project.clips.map(\.id))
    }

    func testOrderingNeedsTwoClips() throws {
        let (model, _) = try makeEditor(try makeProject([1200]))
        XCTAssertFalse(model.canBeginOrdering)
        XCTAssertFalse(model.beginOrdering())
    }
}
