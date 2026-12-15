import CoreGraphics
import CoreMedia
import XCTest
@testable import Mellow

@MainActor
final class ProjectEditorModelTests: XCTestCase {
    private func makeClip(projectID: UUID, seconds: Int64, order: Int) throws -> VlogClip {
        try VlogClip(
            projectID: projectID,
            sourceKind: .recorded,
            mediaRelativePath: try RelativeMediaPath("seed/clip-\(order).mov"),
            sourceDuration: .seconds(seconds),
            trimDuration: .seconds(seconds),
            sortOrder: order
        )
    }

    private func isReady(_ state: ClipThumbnailPresentation) -> Bool {
        if case .ready = state { return true }
        return false
    }

    private func makeProject(clipSeconds: [Int64]) throws -> VlogProject {
        let id = UUID()
        let clips = try clipSeconds.enumerated().map {
            try makeClip(projectID: id, seconds: $0.element, order: $0.offset)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    func testLoadsAndHoldsProject() throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(model.project.id, project.id)
    }

    func testClipsRemainInLogicalSortOrder() throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
    }

    func testFirstClipSelectedInitiallyWhenNonEmpty() throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(model.selectedClipID, project.clips.first?.id)
        XCTAssertEqual(model.selectedClip?.id, project.clips.first?.id)
    }

    func testEmptyProjectHasNoSelection() throws {
        let project = try VlogProject(orientation: .portrait9x16)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        XCTAssertNil(model.selectedClipID)
        XCTAssertNil(model.selectedClip)
    }

    func testSelectingValidClipUpdatesSelection() throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        let second = project.clips[1].id
        model.select(second)
        XCTAssertEqual(model.selectedClipID, second)
        XCTAssertEqual(model.selectedClip?.id, second)
    }

    func testSelectedClipPositionIsOneBasedAndFollowsSelectionReorderAndDelete() async throws {
        let empty = ProjectEditorModel(project: try VlogProject(orientation: .portrait9x16), repository: InMemoryProjectRepository(),
                                       thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(empty.selectedClipPosition.index, 0)
        XCTAssertEqual(empty.selectedClipPosition.count, 0, "0 / 0 for an empty project")

        let project = try makeProject(clipSeconds: [2, 3, 1])
        let repository = InMemoryProjectRepository()
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: repository, thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(model.selectedClipPosition.index, 1)
        XCTAssertEqual(model.selectedClipPosition.count, 3)
        let second = model.orderedClips[1].id
        model.select(second)
        XCTAssertEqual(model.selectedClipPosition.index, 2)
        _ = await model.moveClipLater(id: second)
        XCTAssertEqual(model.selectedClipPosition.index, 3, "the position follows the selected Clip through a reorder")
        let deleted = await model.deleteSelectedClip()
        XCTAssertTrue(deleted)
        XCTAssertEqual(model.selectedClipPosition.count, 2)
        XCTAssertLessThanOrEqual(model.selectedClipPosition.index, 2)
    }

    /// The device validation project (durations in 1/600 s): rounded one by one the Clip labels add up to 32.6 s, but the
    /// project duration is the exact 32.462 s, shown once rounded as 32.5 s by the model and the preview transport.
    func testProjectTotalIsTheExactSumNotTheSumOfRoundedClipLabels() throws {
        let id = UUID()
        let durations: [Int64] = [2260, 2399, 1800, 2399, 2260, 1800, 2399, 2260, 1900]
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("Media/\(index).mov"),
                         sourceDuration: try MediaTime(value: value, timescale: 600), trimDuration: try MediaTime(value: value, timescale: 600),
                         sortOrder: index)
        }
        let model = ProjectEditorModel(project: try VlogProject(id: id, orientation: .portrait9x16, clips: clips),
                                       repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        let labels = model.orderedClips.map { ClipDurationText.string($0.trimDuration) }
        XCTAssertEqual(labels, ["3.8s", "4.0s", "3.0s", "4.0s", "3.8s", "3.0s", "4.0s", "3.8s", "3.2s"])
        let summedLabels = labels.compactMap { Double($0.dropLast()) }.reduce(0, +)
        XCTAssertEqual(summedLabels, 32.6, accuracy: 0.0001, "the rounded labels add up to 32.6 s")
        XCTAssertEqual(CMTime(value: model.totalDuration.value, timescale: CMTimeScale(model.totalDuration.timescale)), CMTime(value: 19477, timescale: 600), "exact total 19477/600 s = 32.462 s")
        XCTAssertEqual(ClipDurationText.string(model.totalDuration), "32.5s")
        let timeline = PreviewTimeline(clips: clips.map(PreviewSourceClip.init))
        XCTAssertEqual(timeline.duration, CMTime(value: 19477, timescale: 600))
        XCTAssertEqual(PreviewTimeText.string(seconds: timeline.duration.seconds), "32.5s", "the transport shows the exact total")
    }

    func testSelectingUnknownClipIsIgnored() throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        let original = model.selectedClipID
        model.select(UUID())
        XCTAssertEqual(model.selectedClipID, original)
    }

    func testTotalDurationMatchesProject() throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(model.totalDuration, project.totalDuration)
        XCTAssertEqual(model.totalDuration, .seconds(6))
    }

    func testSelectionDoesNotMutatePersistedProject() throws {
        let repository = InMemoryProjectRepository()
        let project = try makeProject(clipSeconds: [2, 3])
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: FakeClipThumbnailProvider())

        model.select(project.clips[1].id)

        // Selection is view-only state; the persisted project is untouched.
        let reloaded = try repository.project(id: project.id)
        XCTAssertEqual(reloaded?.clips.map(\.id), project.clips.map(\.id))
        XCTAssertEqual(reloaded?.updatedAt, project.updatedAt)
    }

    // MARK: - Thumbnails (STEP 8)

    func testThumbnailRequestsCoverEveryClipOnceAndCarryClipIdentity() async throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let provider = FakeClipThumbnailProvider()
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        await model.loadThumbnails(displayScale: 3)

        // Requests are issued concurrently (task group); arrival order is not a contract, but
        // membership and multiplicity are: exactly one request per clip, each carrying its identity.
        let requests = await provider.requests
        XCTAssertEqual(requests.count, project.clips.count, "one request per clip")
        XCTAssertEqual(TestSupport.sortedClipIDs(requests), TestSupport.sortedIDs(project.clips.map(\.id)))
        let expectedPixels = ClipThumbnailPixelSize(points: ProjectEditorModel.thumbnailPointSize, scale: 3)
        for clip in project.clips {
            let request = try XCTUnwrap(requests.first { $0.clipID == clip.id }, "\(clip.id)")
            XCTAssertEqual(request.projectID, project.id)
            XCTAssertEqual(request.mediaRelativePath, clip.mediaRelativePath)
            XCTAssertEqual(request.maximumPixelSize, expectedPixels)
        }
        for clip in project.clips { XCTAssertTrue(isReady(model.thumbnail(for: clip.id))) }
    }

    func testOutOfOrderCompletionsMapToTheRightClips() async throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let ids = project.clips.map(\.id)
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 3)
        XCTAssertEqual(model.thumbnail(for: ids[0]), .loading)

        // Clip 3 first, then 1, then 2 — each lands on its own clip, nothing else changes.
        await provider.complete(clipID: ids[2], outcome: .image(seed: 30))
        await waitUntil { self.isReady(model.thumbnail(for: ids[2])) }
        XCTAssertEqual(model.thumbnail(for: ids[0]), .loading)
        XCTAssertEqual(model.thumbnail(for: ids[1]), .loading)

        await provider.complete(clipID: ids[0], outcome: .image(seed: 10))
        await waitUntil { self.isReady(model.thumbnail(for: ids[0])) }
        XCTAssertEqual(model.thumbnail(for: ids[1]), .loading)

        await provider.complete(clipID: ids[1], outcome: .image(seed: 20))
        await load.value
        XCTAssertTrue(ids.allSatisfy { isReady(model.thumbnail(for: $0)) })
        let images = ids.compactMap { id -> CGImage? in if case .ready(let image) = model.thumbnail(for: id) { return image } else { return nil } }
        XCTAssertEqual(Set(images.map { ObjectIdentifier($0) }).count, 3, "three distinct images, none reused across clips")
    }

    func testSelectionWhileThumbnailsAreLoadingIsPreserved() async throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let ids = project.clips.map(\.id)
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 3)
        model.select(ids[1])
        XCTAssertEqual(model.selectedClipID, ids[1])

        for id in ids { await provider.complete(clipID: id) }
        await load.value
        XCTAssertEqual(model.selectedClipID, ids[1], "thumbnail completion never changes selection")
        XCTAssertTrue(ids.allSatisfy { isReady(model.thumbnail(for: $0)) })
    }

    func testFailedThumbnailLeavesClipInPlaceAsUnavailablePlaceholder() async throws {
        let project = try makeProject(clipSeconds: [2, 3, 1])
        let ids = project.clips.map(\.id)
        let provider = FakeClipThumbnailProvider(script: [ids[1]: .failure(.mediaMissing)])
        let repository = InMemoryProjectRepository()
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        await model.loadThumbnails(displayScale: 2)

        XCTAssertEqual(model.orderedClips.map(\.id), ids, "the clip keeps its logical slot")
        XCTAssertTrue(isReady(model.thumbnail(for: ids[0])))
        XCTAssertEqual(model.thumbnail(for: ids[1]), .unavailable)
        XCTAssertTrue(isReady(model.thumbnail(for: ids[2])))
        XCTAssertEqual(model.selectedClipID, ids[0])
        // Presentation fallback only: persistence is untouched.
        let reloaded = try repository.project(id: project.id)
        XCTAssertEqual(reloaded?.clips.map(\.id), ids)
        XCTAssertEqual(reloaded?.updatedAt, project.updatedAt)
    }

    func testReloadingSameProjectKeepsReadyThumbnailsAndRequestIdentity() async throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let provider = FakeClipThumbnailProvider()
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        await model.loadThumbnails(displayScale: 2)
        let first = await provider.requests
        await model.loadThumbnails(displayScale: 2)
        let second = await provider.requests
        XCTAssertEqual(second.count, first.count, "ready thumbnails are not requested again")

        // A second model for the same Project derives identical request identities.
        let again = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)
        await again.loadThumbnails(displayScale: 2)
        let third = await provider.requests
        XCTAssertEqual(third.count, first.count + 2, "the second model requests each clip exactly once")
        // The new model's two requests (the last two arrivals, in any order) are identity-equal to the
        // first model's: same clip, path, trim and pixel size → same cache identity.
        let byIdentity = { (requests: ArraySlice<ClipThumbnailRequest>) in Dictionary(requests.map { ($0, 1) }, uniquingKeysWith: +) }
        XCTAssertEqual(byIdentity(third.suffix(2)), byIdentity(first[...]))
        XCTAssertEqual(Set(first).count, 2, "two distinct identities, no duplicates")
    }

    func testLateResultForStaleRequestIdentityIsDropped() async throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let ids = project.clips.map(\.id)
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        // Load at scale 2, then (before anything completes) at scale 3: the scale-2 identity is stale.
        let stale = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 2)
        let current = Task { await model.loadThumbnails(displayScale: 3) }
        await provider.waitForRequests(count: 4)
        let requests = await provider.requests
        // Select by identity, not by arrival position: the stale request is clip 1 at scale 2, the
        // current one is clip 1 at scale 3 (each load issues its two requests in any order).
        let stalePixels = ClipThumbnailPixelSize(points: ProjectEditorModel.thumbnailPointSize, scale: 2)
        let currentPixels = ClipThumbnailPixelSize(points: ProjectEditorModel.thumbnailPointSize, scale: 3)
        let staleRequest = try XCTUnwrap(requests.first { $0.clipID == ids[0] && $0.maximumPixelSize == stalePixels })
        let currentRequest = try XCTUnwrap(requests.first { $0.clipID == ids[0] && $0.maximumPixelSize == currentPixels })
        XCTAssertEqual(requests.count, 4, "two loads × two clips")
        XCTAssertEqual(TestSupport.sortedClipIDs(requests), TestSupport.sortedIDs(ids + ids))
        XCTAssertNotEqual(staleRequest, currentRequest)

        let staleImage = SyntheticThumbnailImage.make(seed: 1, size: CGSize(width: 4, height: 8))
        model.applyThumbnailResult(.success(staleImage), for: staleRequest)
        XCTAssertEqual(model.thumbnail(for: ids[0]), .loading, "a late result for a superseded identity is not published")

        let currentImage = SyntheticThumbnailImage.make(seed: 2, size: CGSize(width: 4, height: 8))
        model.applyThumbnailResult(.success(currentImage), for: currentRequest)
        XCTAssertEqual(model.thumbnail(for: ids[0]), .ready(currentImage))

        // Settling both loads resumes the stale AND the current continuation for clip 1: only the
        // current-identity image may land; the stale-identity image never does.
        for id in ids { await provider.complete(clipID: id) }
        await stale.value
        await current.value
        guard case .ready(let final) = model.thumbnail(for: ids[0]) else { return XCTFail("clip 1 should be ready") }
        XCTAssertFalse(final === staleImage, "the settled stale task did not overwrite the current image")
        let published = await provider.requests.filter { $0 == staleRequest }.count
        XCTAssertEqual(published, 1, "the stale identity was requested exactly once and then abandoned")
    }

    func testResultForForeignProjectOrClipIsNeverApplied() async throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let other = try makeProject(clipSeconds: [2])
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)
        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 2)
        let pixels = ClipThumbnailPixelSize(points: ProjectEditorModel.thumbnailPointSize, scale: 2)
        let image = SyntheticThumbnailImage.make(seed: 1, size: CGSize(width: 4, height: 8))

        // Same clip position in a different Project.
        model.applyThumbnailResult(.success(image), for: ClipThumbnailRequest(clip: other.clips[0], maximumPixelSize: pixels))
        // A clip that is not part of this Project at all.
        let foreignClip = try makeClip(projectID: project.id, seconds: 1, order: 9)
        model.applyThumbnailResult(.success(image), for: ClipThumbnailRequest(clip: foreignClip, maximumPixelSize: pixels))

        XCTAssertTrue(model.thumbnailStates.isEmpty)
        XCTAssertEqual(model.thumbnail(for: other.clips[0].id), .loading)
        for clip in project.clips { await provider.complete(clipID: clip.id) }
        await load.value
    }

    func testStoppingLoadInvalidatesLateResults() async throws {
        let project = try makeProject(clipSeconds: [2, 3])
        let ids = project.clips.map(\.id)
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 2)
        let requestsSoFar = await provider.requests
        let request = try XCTUnwrap(requestsSoFar.first { $0.clipID == ids[0] })

        // The screen went away (Project change / navigation): the load is stopped, then a result lands.
        model.stopThumbnailLoading()
        XCTAssertNil(model.currentThumbnailRequest(for: ids[0]))
        model.applyThumbnailResult(.success(SyntheticThumbnailImage.make(seed: 1, size: CGSize(width: 4, height: 8))), for: request)
        XCTAssertEqual(model.thumbnail(for: ids[0]), .loading)

        for id in ids { await provider.complete(clipID: id) }
        await load.value
        XCTAssertTrue(model.thumbnailStates.isEmpty, "nothing from the stopped load was published")
    }

    func testCancelledLoadDoesNotMarkClipsUnavailable() async throws {
        let project = try makeProject(clipSeconds: [2])
        let provider = FakeClipThumbnailProvider(gated: true)
        let model = ProjectEditorModel(project: project, repository: InMemoryProjectRepository(), thumbnails: provider)

        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 1)
        load.cancel()
        await provider.complete(clipID: project.clips[0].id, outcome: .failure(.cancelled))
        await load.value
        XCTAssertEqual(model.thumbnail(for: project.clips[0].id), .loading)
    }

    // MARK: - Reorder + autosave (STEP 9)

    private func makeEditor(clipSeconds: [Int64] = [2, 3, 1], provider: FakeClipThumbnailProvider = FakeClipThumbnailProvider()) throws -> (ProjectEditorModel, FailableProjectRepository, [UUID]) {
        let repository = FailableProjectRepository()
        let project = try makeProject(clipSeconds: clipSeconds)
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: repository, thumbnails: provider)
        return (model, repository, project.clips.map(\.id))
    }

    func testDropMovesThirdClipFirstAndNormalisesSortOrder() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])

        XCTAssertTrue(model.beginReorder(clipID: c))
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [c, a, b])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.sortOrder), [0, 1, 2])
        XCTAssertNil(model.draggingClipID)
        XCTAssertNil(model.previewOrder)
        XCTAssertNil(model.editorMessage)
    }

    func testDropMovesFirstClipLast() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])

        model.beginReorder(clipID: a)
        model.previewReorder(toIndex: 2)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.orderedClips.map(\.id), [b, c, a])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [b, c, a])
    }

    func testDropAtSameIndexWritesNothing() async throws {
        let (model, repository, ids) = try makeEditor()
        let before = model.project

        model.beginReorder(clipID: ids[1])
        model.previewReorder(toIndex: 1)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.project, before, "no mutation, not even updatedAt")
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertEqual(model.selectedClipID, ids[1], "the pressed clip is still selected")
    }

    func testPreviewChangesDisplayedOrderButNotCommittedOrderOrRepository() throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])

        model.beginReorder(clipID: c)
        XCTAssertEqual(model.dragTargetIndex, 2)
        model.previewReorder(toIndex: 1)
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c, b])
        XCTAssertEqual(model.dragTargetIndex, 1)
        model.previewReorder(toIndex: 0)
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        model.previewReorder(toIndex: 7)
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c], "indices are clamped")

        XCTAssertEqual(model.committedClips.map(\.id), [a, b, c])
        XCTAssertEqual(model.project.clips.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(repository.updateCount, 0, "nothing is written while dragging")
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [a, b, c])
    }

    func testCancelRestoresCommittedOrderWithoutAnyWrite() throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])

        model.beginReorder(clipID: c)
        model.previewReorder(toIndex: 0)
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        model.cancelReorder()

        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertNil(model.draggingClipID)
        XCTAssertNil(model.previewOrder)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertEqual(model.selectedClipID, c, "selection stays on the pressed clip")
        XCTAssertNil(model.editorMessage)
    }

    func testSuccessfulDropWritesExactlyOnce() async throws {
        let (model, repository, ids) = try makeEditor()

        model.beginReorder(clipID: ids[2])
        model.previewReorder(toIndex: 1)
        model.previewReorder(toIndex: 0)
        model.previewReorder(toIndex: 1)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(repository.updateCount, 1, "midpoint crossings never write; the drop writes once")
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [ids[0], ids[2], ids[1]])
    }

    func testPersistenceFailureRestoresOrderAndReportsRecoverableError() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        let before = model.project
        repository.updateFails = true

        model.beginReorder(clipID: c)
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c], "the committed order is restored")
        XCTAssertEqual(model.project, before)
        XCTAssertEqual(model.editorMessage, .changesNotSaved, "priorConfirmed after a thrown save")
        XCTAssertEqual(model.editorMessage?.title, "변경사항을 저장하지 못했어요")
        XCTAssertEqual(model.editorMessage?.message, "프로젝트에 변경사항이 저장되지 않았어요.")
        XCTAssertFalse(model.canUndo, "history unchanged")
        XCTAssertEqual(model.selectedClipID, c, "selection is kept")
        XCTAssertEqual(try repository.project(id: model.project.id), before, "the store is untouched")
        XCTAssertFalse(model.isCommittingMutation)

        // Recoverable: the user simply reorders again once the store cooperates.
        repository.updateFails = false
        model.editorMessage = nil
        model.beginReorder(clipID: c)
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertNil(model.editorMessage)
    }

    func testReadBackMismatchIsTreatedAsFailure() async throws {
        // A repository that accepts the write but does not actually persist the new order.
        @MainActor final class SwallowingRepository: ProjectRepository {
            let inner = InMemoryProjectRepository()
            func create(_ project: VlogProject) throws { try inner.create(project) }
            func project(id: UUID) throws -> VlogProject? { try inner.project(id: id) }
            func recentProjects() throws -> [VlogProject] { try inner.recentProjects() }
            func update(_ project: VlogProject) throws {}
            func finalizeDeletedClip(projectID: UUID, clipID: UUID) throws {}
            func deleteProject(id: UUID) throws { try inner.deleteProject(id: id) }
            func replaceProject(previousID: UUID, with project: VlogProject) throws { try inner.replaceProject(previousID: previousID, with: project) }
            func observePersistedProject(id: UUID) -> ObservedProjectRecord { inner.observePersistedProject(id: id) }
            func observePersistedState(for expectation: ProjectSaveExpectation) -> PersistedStateObservation { inner.observePersistedState(for: expectation) }
            func observeCurrentProjectID() -> ObservedCurrentProject { inner.observeCurrentProjectID() }
        }
        let repository = SwallowingRepository()
        let project = try makeProject(clipSeconds: [2, 3, 1])
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: repository, thumbnails: FakeClipThumbnailProvider())

        model.beginReorder(clipID: project.clips[2].id)
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.project, project, "an unverified write is not shown as a success")
        XCTAssertEqual(model.reconciliation, .saveUnverified, "save returned, intended state not observed (D8.0 / P2)")
        XCTAssertNil(model.editorMessage)
        XCTAssertFalse(model.canUndo)
    }

    func testSelectionFollowsDraggedClipIdentity() async throws {
        let (model, _, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        model.select(a)

        XCTAssertTrue(model.beginReorder(clipID: c))
        XCTAssertEqual(model.selectedClipID, c, "lifting selects the clip")
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertEqual(model.selectedClipID, c)
        XCTAssertEqual(model.selectedClip?.id, c)
        XCTAssertEqual(model.orderedClips.firstIndex { $0.id == model.selectedClipID }, 0, "identity, not the old index")
    }

    func testReorderKeepsTotalDurationClipIdentitiesAndMetadata() async throws {
        let (model, repository, ids) = try makeEditor(clipSeconds: [2, 3, 1])
        let before = model.project
        let total = model.totalDuration

        model.beginReorder(clipID: ids[2])
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(model.totalDuration, total)
        XCTAssertEqual(model.totalDuration, .seconds(6))
        XCTAssertEqual(Set(model.orderedClips.map(\.id)), Set(ids), "same clip set, same identities")
        XCTAssertEqual(model.project.orientation, before.orientation)
        XCTAssertEqual(model.project.id, before.id)
        for clip in model.orderedClips {
            let original = try XCTUnwrap(before.clips.first { $0.id == clip.id })
            XCTAssertEqual(clip.mediaRelativePath, original.mediaRelativePath)
            XCTAssertEqual(clip.trimStart, original.trimStart)
            XCTAssertEqual(clip.trimDuration, original.trimDuration)
            XCTAssertEqual(clip.sourceDuration, original.sourceDuration)
            XCTAssertEqual(clip.createdAt, original.createdAt)
            XCTAssertEqual(clip.framing, original.framing)
        }
        XCTAssertEqual(try repository.project(id: before.id)?.clips.count, 3, "the same-clip-set update removed nothing")
    }

    func testThumbnailsStayAttachedToClipIdsAcrossReorder() async throws {
        let provider = FakeClipThumbnailProvider(gated: true)
        let (model, _, ids) = try makeEditor(provider: provider)
        let (a, b, c) = (ids[0], ids[1], ids[2])

        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 3)
        await provider.complete(clipID: a, outcome: .image(seed: 1))
        await waitUntil { self.isReady(model.thumbnail(for: a)) }
        guard case .ready(let imageA) = model.thumbnail(for: a) else { return XCTFail("A ready") }

        // Reorder while B and C are still loading: the in-flight requests keep their identity.
        model.beginReorder(clipID: c)
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertEqual(model.thumbnail(for: a), .ready(imageA), "A's image moved with A")
        XCTAssertEqual(model.thumbnail(for: c), .loading)

        await provider.complete(clipID: c, outcome: .image(seed: 3))
        await provider.complete(clipID: b, outcome: .image(seed: 2))
        await load.value
        XCTAssertTrue(ids.allSatisfy { isReady(model.thumbnail(for: $0)) }, "late results still land: sortOrder is not part of the identity")
        XCTAssertEqual(model.thumbnail(for: a), .ready(imageA))
        let requests = await provider.requests
        XCTAssertEqual(requests.count, 3, "no regeneration because of the reorder")

        // A subsequent load asks for nothing: every thumbnail is still ready under its clip id.
        await model.loadThumbnails(displayScale: 2)
        let afterReload = await provider.requests
        XCTAssertEqual(afterReload.count, 3)
    }

    func testReentrantCommitDuringPersistenceIsRefused() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        var nestedAccepted: Bool?
        repository.onUpdate = {
            XCTAssertTrue(model.isCommittingMutation)
            XCTAssertTrue(model.isNavigationLocked)
            // A second commit arriving while the first is being written must not race it.
            XCTAssertFalse(model.beginReorder(clipID: a), "no new lift while committing")
            nestedAccepted = model.canUndo || model.canDeleteSelectedClip || model.canAddClips
        }

        model.beginReorder(clipID: c)
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value

        XCTAssertEqual(nestedAccepted, false)
        XCTAssertEqual(repository.updateCount, 1, "exactly one write, no overlapping update")
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [c, a, b])
        XCTAssertFalse(model.isCommittingMutation)
    }

    func testBeginReorderIsRefusedForUnknownOrAlreadyLiftedClip() throws {
        let (model, _, ids) = try makeEditor()
        XCTAssertFalse(model.beginReorder(clipID: UUID()))
        XCTAssertEqual(model.reorderActivationCount, 0)
        XCTAssertTrue(model.beginReorder(clipID: ids[0]))
        XCTAssertEqual(model.reorderActivationCount, 1, "one activation event → one haptic")
        XCTAssertFalse(model.beginReorder(clipID: ids[1]), "only one lifted clip at a time")
        XCTAssertEqual(model.reorderActivationCount, 1)
        XCTAssertEqual(model.draggingClipID, ids[0])
    }

    // MARK: Accessibility Move Earlier / Move Later

    func testMoveEarlierAndLaterUseTheSameAutosavePath() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])

        await XCTAssertEqualAsync(await model.moveClipEarlier(id: b), 1, "B: index 1 → 0, announced as position 1")
        XCTAssertEqual(model.orderedClips.map(\.id), [b, a, c])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [b, a, c])
        XCTAssertEqual(repository.updateCount, 1)
        XCTAssertEqual(model.selectedClipID, b, "the moved clip is selected")

        await XCTAssertEqualAsync(await model.moveClipLater(id: b), 2)
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [a, b, c])
        XCTAssertEqual(repository.updateCount, 2)
        XCTAssertNil(model.editorMessage)
    }

    func testMoveActionsRespectBoundaries() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, _, c) = (ids[0], ids[1], ids[2])

        XCTAssertFalse(model.canMoveEarlier(a), "first clip has no Move Earlier")
        XCTAssertTrue(model.canMoveLater(a))
        XCTAssertTrue(model.canMoveEarlier(c))
        XCTAssertFalse(model.canMoveLater(c), "last clip has no Move Later")
        XCTAssertFalse(model.canMoveEarlier(UUID()))

        await XCTAssertNilAsync(await model.moveClipEarlier(id: a))
        await XCTAssertNilAsync(await model.moveClipLater(id: c))
        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testMoveActionPersistenceFailureRollsBack() async throws {
        let (model, repository, ids) = try makeEditor()
        repository.updateFails = true

        await XCTAssertNilAsync(await model.moveClipEarlier(id: ids[1]))

        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), ids)
    }

    // MARK: - Delete + session Undo / Redo history (STEP 10, ADR-021 / ADR-038)

    func testFreshEditorHasEmptyHistory() async throws {
        let (model, _, _) = try makeEditor()
        XCTAssertFalse(model.canUndo)
        XCTAssertFalse(model.canRedo)
        XCTAssertTrue(model.undoStack.isEmpty)
        XCTAssertTrue(model.redoStack.isEmpty)
        XCTAssertNil(model.undoTarget)
        XCTAssertNil(model.redoTarget)
        await XCTAssertFalseAsync(await model.undo())
        await XCTAssertFalseAsync(await model.redo())
    }

    func testSelectionOnlyChangeIsNotHistory() throws {
        let (model, repository, ids) = try makeEditor()
        model.select(ids[2])
        model.select(ids[0])
        XCTAssertFalse(model.canUndo)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testReorderUndoRedoRoundTrip() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        model.beginReorder(clipID: c); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // C A B
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canRedo)
        XCTAssertEqual(model.undoTarget, .reorder)
        let updatedAtAfterEdit = model.project.updatedAt

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(model.selectedClipID, c, "the reordered clip stays selected when still active")
        XCTAssertFalse(model.canUndo)
        XCTAssertTrue(model.canRedo)
        XCTAssertEqual(model.redoTarget, .reorder)
        XCTAssertGreaterThanOrEqual(model.project.updatedAt, updatedAtAfterEdit, "Undo is a new edit: recency never moves backwards")
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [a, b, c])

        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canRedo)
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [c, a, b])
        XCTAssertEqual(repository.updateCount, 3, "edit, undo, redo — one write each")
        XCTAssertEqual(model.project.id, ids.isEmpty ? UUID() : model.project.id)
    }

    func testSameIndexDropAndCancelledDragLeaveNoHistory() async throws {
        let (model, repository, ids) = try makeEditor()
        model.beginReorder(clipID: ids[1]); model.previewReorder(toIndex: 1); _ = await model.commitReorder()?.value
        model.beginReorder(clipID: ids[2]); model.previewReorder(toIndex: 0); model.cancelReorder()
        XCTAssertFalse(model.canUndo)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testDeleteRemovesClipFromActiveTimelineKeepsItDurableAndEntersHistory() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        let originalB = model.project.clips[1]

        await XCTAssertTrueAsync(await model.deleteClip(id: b))

        XCTAssertEqual(model.orderedClips.map(\.id), [a, c])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b], "durable pending deletion")
        XCTAssertEqual(model.project.deletedClips[0].mediaRelativePath, originalB.mediaRelativePath)
        XCTAssertTrue(model.canUndo)
        XCTAssertEqual(model.undoTarget, .delete)
        XCTAssertFalse(model.canRedo)
        XCTAssertEqual(repository.updateCount, 1)
        let stored = try XCTUnwrap(try repository.project(id: model.project.id))
        XCTAssertEqual(stored.clips.map(\.id), [a, c])
        XCTAssertEqual(stored.deletedClips.map(\.id), [b])
        XCTAssertNil(model.editorMessage)
        await XCTAssertFalseAsync(await model.deleteClip(id: b), "a pending-deleted clip cannot be deleted again")
        XCTAssertFalse(model.beginReorder(clipID: b), "…or lifted for reorder")
        model.select(b)
        XCTAssertNotEqual(model.selectedClipID, b, "…or selected")
    }

    func testDeletingSelectedClipSelectsClipNowAtItsPositionElsePrevious() async throws {
        let (model, _, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        model.select(b)
        await XCTAssertTrueAsync(await model.deleteSelectedClip())
        XCTAssertEqual(model.selectedClipID, c, "the clip that moved into B's position")
        await XCTAssertTrueAsync(await model.deleteSelectedClip())          // delete C (now last)
        XCTAssertEqual(model.orderedClips.map(\.id), [a])
        XCTAssertEqual(model.selectedClipID, a, "no clip at that position any more → previous")
        XCTAssertEqual(model.undoStack.count, 2)
    }

    func testDeletingUnselectedClipKeepsSelection() async throws {
        let (model, _, ids) = try makeEditor()
        model.select(ids[2])
        await XCTAssertTrueAsync(await model.deleteClip(id: ids[0]))
        XCTAssertEqual(model.selectedClipID, ids[2])
        XCTAssertEqual(model.orderedClips.map(\.id), [ids[1], ids[2]])
    }

    func testDeleteUndoRedoUndoKeepsExactClipIdentity() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        let originalB = model.project.clips[1]
        model.select(b)

        await model.deleteClip(id: b)                                  // A C + B pending
        await XCTAssertTrueAsync(await model.undo())                              // A B C
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertEqual(model.orderedClips[1], originalB, "same UUID, media, kind, durations, trim, framing, createdAt, no deletion")
        XCTAssertTrue(model.project.deletedClips.isEmpty)
        XCTAssertEqual(model.selectedClipID, b, "undoing the Delete re-selects the deleted clip")
        XCTAssertEqual(model.totalDuration, .seconds(6))

        await XCTAssertTrueAsync(await model.redo())                              // A C + B pending again
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b])
        XCTAssertEqual(model.project.deletedClips[0].id, originalB.id, "same UUID pending-deleted, no duplicate")
        XCTAssertEqual(model.project.deletedClips[0].mediaRelativePath, originalB.mediaRelativePath)
        XCTAssertEqual(model.selectedClipID, c, "selection matches the captured post-Delete state")
        XCTAssertEqual(model.totalDuration, .seconds(3))
        XCTAssertEqual(model.project.durableClips.count, 3, "never a fourth clip")

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips[1], originalB)
        let stored = try XCTUnwrap(try repository.project(id: model.project.id))
        XCTAssertEqual(stored.clips, model.project.clips)
        XCTAssertTrue(stored.deletedClips.isEmpty)
        XCTAssertEqual(repository.updateCount, 4)
    }

    func testTwoDeletesUndoInReverseChronologicalOrderAndRedoForward() async throws {
        let (model, _, ids) = try makeEditor(clipSeconds: [1, 2, 3, 4])
        let (a, b, c, d) = (ids[0], ids[1], ids[2], ids[3])
        await model.deleteClip(id: b)                                  // A C D
        await model.deleteClip(id: c)                                  // A D
        XCTAssertEqual(model.orderedClips.map(\.id), [a, d])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b, c])

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c, d], "the later Delete (C) is undone first")
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b])
        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c, d])
        XCTAssertTrue(model.project.deletedClips.isEmpty)
        XCTAssertFalse(model.canUndo)

        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c, d])
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, d])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b, c])
        XCTAssertFalse(model.canRedo)
    }

    func testReorderThenDeleteUndoesDeleteFirstThenReorder() async throws {
        let (model, repository, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        model.beginReorder(clipID: c); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // C A B
        await model.deleteClip(id: b)                                                                    // C A
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a])
        XCTAssertEqual(model.undoStack.map(\.kind), [.reorder, .delete])

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b], "Delete undone, reorder kept")
        XCTAssertEqual(model.undoTarget, .reorder)
        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c], "then the reorder")
        XCTAssertFalse(model.canUndo)
        XCTAssertEqual(model.redoStack.map(\.kind), [.delete, .reorder])

        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a])
        XCTAssertEqual(try repository.project(id: model.project.id)?.clips.map(\.id), [c, a])
    }

    func testGlobalUndoIsChronologicalNotAnchorSelective() async throws {
        // Delete B, reorder D front: one Undo reverts the reorder (A C D), not a selective restore (D A B C).
        let (model, _, ids) = try makeEditor(clipSeconds: [1, 2, 3, 4])
        let (a, b, c, d) = (ids[0], ids[1], ids[2], ids[3])
        await model.deleteClip(id: b)                                                                    // A C D
        model.beginReorder(clipID: d); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // D A C
        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c, d])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b], "B is still pending-deleted after one Undo")
        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c, d])
    }

    func testNewEditAfterUndoClearsRedo() async throws {
        let (model, _, ids) = try makeEditor()
        let (a, b, c) = (ids[0], ids[1], ids[2])
        model.beginReorder(clipID: c); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // C A B
        await XCTAssertTrueAsync(await model.undo())                                                                // A B C
        XCTAssertTrue(model.canRedo)
        await XCTAssertTrueAsync(await model.deleteClip(id: b))                                                     // A C
        XCTAssertFalse(model.canRedo, "the abandoned reorder future is discarded")
        XCTAssertTrue(model.redoStack.isEmpty)
        XCTAssertEqual(model.undoStack.map(\.kind), [.delete])
        await XCTAssertFalseAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c])
    }

    func testDeletingOnlyClipLeavesValidEmptyProjectAndUndoRedoRoundTrip() async throws {
        let (model, repository, ids) = try makeEditor(clipSeconds: [4])
        await XCTAssertTrueAsync(await model.deleteSelectedClip())
        XCTAssertTrue(model.orderedClips.isEmpty)
        XCTAssertNil(model.selectedClipID)
        XCTAssertEqual(model.totalDuration, .zero)
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canDeleteSelectedClip)
        let stored = try XCTUnwrap(try repository.project(id: model.project.id), "the project survives")
        XCTAssertTrue(stored.clips.isEmpty)
        XCTAssertEqual(stored.deletedClips.map(\.id), ids)

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(model.selectedClipID, ids[0], "selection restored with the edit")
        XCTAssertEqual(model.totalDuration, .seconds(4))
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertTrue(model.orderedClips.isEmpty)
        XCTAssertNil(model.selectedClipID)
        XCTAssertEqual(model.totalDuration, .zero)
    }

    func testDeletePersistenceFailureRestoresTimelineSelectionTotalAndLeavesNoHistory() async throws {
        let (model, repository, ids) = try makeEditor()
        let before = model.project
        model.select(ids[1])
        repository.updateFails = true

        await XCTAssertFalseAsync(await model.deleteSelectedClip())

        XCTAssertEqual(model.project, before, "nothing hidden: the deletion was never durable")
        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(model.selectedClipID, ids[1])
        XCTAssertEqual(model.totalDuration, .seconds(6))
        XCTAssertFalse(model.canUndo, "a failed edit is not history")
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(try repository.project(id: before.id), before)
    }

    func testFailedUndoAndRedoLeaveStateAndStacksUnchanged() async throws {
        let (model, repository, ids) = try makeEditor()
        await model.deleteClip(id: ids[1])
        let deletedState = model.project
        let stacks = (model.undoStack, model.redoStack)
        repository.updateFails = true

        await XCTAssertFalseAsync(await model.undo())
        XCTAssertEqual(model.project, deletedState)
        XCTAssertEqual(model.undoStack, stacks.0)
        XCTAssertEqual(model.redoStack, stacks.1)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(model.editorMessage?.title, "변경사항을 저장하지 못했어요")
        XCTAssertEqual(try repository.project(id: deletedState.id), deletedState)

        repository.updateFails = false
        model.editorMessage = nil
        await XCTAssertTrueAsync(await model.undo())
        let restoredState = model.project
        let stacks2 = (model.undoStack, model.redoStack)
        repository.updateFails = true
        await XCTAssertFalseAsync(await model.redo())
        XCTAssertEqual(model.project, restoredState)
        XCTAssertEqual(model.undoStack, stacks2.0)
        XCTAssertEqual(model.redoStack, stacks2.1)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        repository.updateFails = false
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), [ids[0], ids[2]])
    }

    func testTotalDurationFollowsActiveClipsThroughHistory() async throws {
        let (model, _, ids) = try makeEditor(clipSeconds: [2, 3, 1])
        await model.deleteClip(id: ids[1])
        XCTAssertEqual(model.totalDuration, .seconds(3))
        await model.deleteClip(id: ids[0])
        XCTAssertEqual(model.totalDuration, .seconds(1))
        await model.undo()
        XCTAssertEqual(model.totalDuration, .seconds(3))
        await model.undo()
        XCTAssertEqual(model.totalDuration, .seconds(6))
        await model.redo()
        XCTAssertEqual(model.totalDuration, .seconds(3))
    }

    func testHistoryRestoreKeepsProjectIdentityAndMovesUpdatedAtForward() async throws {
        let (model, _, ids) = try makeEditor()
        let identity = (model.project.id, model.project.createdAt, model.project.orientation)
        await model.deleteClip(id: ids[0])
        let afterDelete = model.project.updatedAt
        await model.undo()
        XCTAssertEqual(model.project.id, identity.0)
        XCTAssertEqual(model.project.createdAt, identity.1)
        XCTAssertEqual(model.project.orientation, identity.2)
        XCTAssertGreaterThanOrEqual(model.project.updatedAt, afterDelete)
        XCTAssertEqual(Set(model.project.durableClips.map(\.id)), Set(ids))
    }

    func testLateThumbnailResultCannotResurrectDeletedClipAndUndoReusesIdentity() async throws {
        let provider = FakeClipThumbnailProvider(gated: true)
        let (model, _, ids) = try makeEditor(provider: provider)
        let (a, b, c) = (ids[0], ids[1], ids[2])
        let load = Task { await model.loadThumbnails(displayScale: 2) }
        await provider.waitForRequests(count: 3)
        let requests = await provider.requests
        let requestB = try XCTUnwrap(requests.first { $0.clipID == b })
        await provider.complete(clipID: a, outcome: .image(seed: 1))
        await waitUntil { self.isReady(model.thumbnail(for: a)) }
        guard case .ready(let imageA) = model.thumbnail(for: a) else { return XCTFail("A ready") }

        await model.deleteClip(id: b)
        XCTAssertNil(model.currentThumbnailRequest(for: b), "a pending-deleted clip has no current request")
        model.applyThumbnailResult(.success(SyntheticThumbnailImage.make(seed: 9, size: CGSize(width: 4, height: 8))), for: requestB)
        XCTAssertEqual(model.thumbnail(for: b), .loading, "late result for the deleted clip is dropped")
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c])

        await provider.complete(clipID: b)
        await provider.complete(clipID: c, outcome: .image(seed: 3))
        await load.value
        await model.loadThumbnails(displayScale: 2)
        let after = await provider.requests
        XCTAssertEqual(after.count, 3, "no request for the deleted clip")

        await model.undo()
        XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertEqual(model.currentThumbnailRequest(for: b), requestB, "identical request identity after Undo")
        XCTAssertEqual(model.thumbnail(for: a), .ready(imageA), "A's image untouched by history")
        await model.redo()
        XCTAssertNil(model.currentThumbnailRequest(for: b))
    }

    func testReorderHistoryNeverRegeneratesThumbnails() async throws {
        let provider = FakeClipThumbnailProvider()
        let (model, _, ids) = try makeEditor(provider: provider)
        await model.loadThumbnails(displayScale: 2)
        let requested = await provider.requests.count
        model.beginReorder(clipID: ids[2]); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value
        await model.undo(); await model.redo()
        await model.loadThumbnails(displayScale: 2)
        let after = await provider.requests.count
        XCTAssertEqual(after, requested, "sortOrder is not part of the thumbnail identity")
        XCTAssertTrue(ids.allSatisfy { isReady(model.thumbnail(for: $0)) })
    }

    func testReorderIgnoresPendingDeletedClipAndAutosaveKeepsPendingDeletions() async throws {
        let (model, repository, ids) = try makeEditor(clipSeconds: [1, 2, 3, 4])
        let (a, b, c, d) = (ids[0], ids[1], ids[2], ids[3])
        await model.deleteClip(id: b)
        await model.deleteClip(id: c)
        model.beginReorder(clipID: d)
        XCTAssertEqual(model.previewOrder, [a, d], "drag slots contain active clips only")
        model.previewReorder(toIndex: 0)
        _ = await model.commitReorder()?.value
        XCTAssertEqual(model.orderedClips.map(\.id), [d, a])
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1])
        let stored = try XCTUnwrap(try repository.project(id: model.project.id))
        XCTAssertEqual(stored.deletedClips.map(\.id), [b, c], "multiple pending deletions survive normal autosave")
        XCTAssertEqual(stored.durableClips.count, 4)
    }

    func testReopenedModelKeepsPersistedStateWithEmptyHistory() async throws {
        let (model, repository, ids) = try makeEditor()
        await model.deleteClip(id: ids[1])
        model.beginReorder(clipID: ids[2]); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value
        XCTAssertTrue(model.canUndo)
        // Leaving the Editor / process termination: a new model is built from what the store holds.
        let stored = try XCTUnwrap(try repository.project(id: model.project.id))
        let reopened = ProjectEditorModel(project: stored, repository: repository, thumbnails: FakeClipThumbnailProvider())
        XCTAssertEqual(reopened.orderedClips.map(\.id), [ids[2], ids[0]], "persisted state retained")
        XCTAssertEqual(reopened.project.deletedClips.map(\.id), [ids[1]], "B absent from the timeline but durable")
        XCTAssertFalse(reopened.canUndo, "history is session-local")
        XCTAssertFalse(reopened.canRedo)
        await XCTAssertFalseAsync(await reopened.undo())
        XCTAssertEqual(reopened.totalDuration, .seconds(3))
        XCTAssertEqual(repository.updateCount, 2, "no write on reopen, nothing finalized")
    }

    func testMutationsAreRefusedWhileDraggingOrCommitting() async throws {
        let (model, repository, ids) = try makeEditor()
        await model.deleteClip(id: ids[2])
        model.beginReorder(clipID: ids[0])
        XCTAssertFalse(model.canDeleteSelectedClip)
        XCTAssertFalse(model.canUndo, "history controls disabled while a clip is lifted")
        await XCTAssertFalseAsync(await model.deleteSelectedClip())
        await XCTAssertFalseAsync(await model.undo())
        model.cancelReorder()
        XCTAssertTrue(model.canUndo)

        var nested: [Bool] = []
        repository.onUpdate = {
            XCTAssertFalse(model.canUndo); XCTAssertFalse(model.canRedo)
            nested.append(model.canDeleteSelectedClip)
            nested.append(model.canUndo)
            nested.append(model.canRedo)
            nested.append(model.beginReorder(clipID: ids[0]))
        }
        await XCTAssertTrueAsync(await model.deleteClip(id: ids[1]))
        XCTAssertEqual(nested, [false, false, false, false], "no mutation may race an in-flight commit")
        XCTAssertEqual(repository.updateCount, 2)
        XCTAssertEqual(model.orderedClips.map(\.id), [ids[0]])
    }

    // MARK: - Add Clips (STEP 11, ADR-037) + history

    /// Real store under a temporary root, fake selector fed with real fixture media, real validator.
    private struct AddHarness {
        let root: URL
        let store: ProjectMediaStore
        let selector: FakeProjectMediaSelector
        let acquisition: EditorClipAcquisition
        func cleanup() { try? FileManager.default.removeItem(at: root) }
    }

    private func makeAddHarness(script: FakeProjectMediaSelector.Script, storage: ProjectStorageVerdict = .sufficient, inspector: (any ProjectMediaInspecting)? = nil) -> AddHarness {
        let root = TestSupport.temporaryRoot("editor-add")
        let store = ProjectMediaStore(root: root)
        let selector = FakeProjectMediaSelector(script: script)
        let appender = ProjectClipAppendCoordinator(
            mediaStore: store,
            validator: Phase5ReadyMediaValidator(inspector: inspector ?? AVAssetProjectMediaInspector()),
            storage: FakeProjectStorageGate(verdict: storage)
        )
        return AddHarness(root: root, store: store, selector: selector, acquisition: EditorClipAcquisition(mediaStore: store, mediaSelector: selector, storageGate: FakeProjectStorageGate(verdict: storage), appender: appender, lifecycle: ProjectLifecycleOperationGate()))
    }

    private func makeAddEditor(clipSeconds: [Int64] = [2, 3], harness: AddHarness, provider: FakeClipThumbnailProvider = FakeClipThumbnailProvider()) throws -> (ProjectEditorModel, FailableProjectRepository, [UUID]) {
        let repository = FailableProjectRepository()
        let project = try makeProject(clipSeconds: clipSeconds)
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: repository, thumbnails: provider, acquisition: harness.acquisition)
        return (model, repository, project.clips.map(\.id))
    }

    private func seconds(_ time: MediaTime) -> Double { Double(time.value) / Double(time.timescale) }

    private func mediaFiles(_ root: URL, projectID: UUID) -> [String] {
        let directory = root.appendingPathComponent("Projects/\(projectID.uuidString)/Media")
        return ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
    }

    func testAddSingleClipAppendsSelectsAndEntersHistoryWithOneWrite() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        let before = model.project

        XCTAssertTrue(model.canAddClips)
        let added = await model.addClips()

        XCTAssertEqual(added, 1)
        XCTAssertEqual(model.orderedClips.count, 3)
        XCTAssertEqual(Array(model.orderedClips.prefix(2).map(\.id)), ids, "existing clips untouched, in place")
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2])
        let c = model.orderedClips[2]
        XCTAssertEqual(c.projectID, before.id)
        XCTAssertEqual(c.sourceKind, .imported)
        XCTAssertEqual(seconds(c.trimDuration), 2, accuracy: 0.001)
        XCTAssertEqual(c.mediaRelativePath.value, "Projects/\(before.id.uuidString)/Media/\(c.id.uuidString).mov")
        let exists1 = await harness.store.fileExists(c.mediaRelativePath)
        XCTAssertTrue(exists1, "Project-owned copy exists")
        XCTAssertEqual(model.selectedClipID, c.id, "first newly added clip is selected")
        XCTAssertEqual(seconds(model.totalDuration), 7, accuracy: 0.001)
        XCTAssertEqual(repository.updateCount, 1)
        XCTAssertEqual(model.undoStack.map(\.kind), [.add])
        XCTAssertTrue(model.redoStack.isEmpty)
        XCTAssertEqual(model.undoTarget, .add)
        XCTAssertEqual(model.project.id, before.id); XCTAssertEqual(model.project.createdAt, before.createdAt)
        XCTAssertEqual(model.project.orientation, before.orientation)
        XCTAssertTrue(model.project.deletedClips.isEmpty)
        XCTAssertEqual(try repository.project(id: before.id)?.clips.map(\.id), model.orderedClips.map(\.id))
        XCTAssertFalse(model.isAddingClips)
        XCTAssertNil(model.editorMessage)
        XCTAssertEqual(harness.selector.selectionCount, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: harness.root.appendingPathComponent("ProjectWorkspace").path) && !((try? FileManager.default.contentsOfDirectory(atPath: harness.root.appendingPathComponent("ProjectWorkspace").path))?.isEmpty ?? true), "workspace discarded")
    }

    func testAddMultipleClipsPreservesPickerOrderAsOneEdit() async throws {
        let a = try await TestMediaFixtures.shared.portrait(seconds: 2, name: "add-a")
        let b = try await TestMediaFixtures.shared.portrait(seconds: 3, name: "add-b")
        let harness = makeAddHarness(script: .fixtures([a, b]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)

        let added1 = await model.addClips()
        XCTAssertEqual(added1, 2)
        XCTAssertEqual(model.orderedClips.count, 4)
        XCTAssertEqual(seconds(model.orderedClips[2].trimDuration), 2, accuracy: 0.001, "picker order: a then b")
        XCTAssertEqual(seconds(model.orderedClips[3].trimDuration), 3, accuracy: 0.001)
        XCTAssertEqual(model.orderedClips.map(\.sortOrder), [0, 1, 2, 3])
        XCTAssertEqual(model.selectedClipID, model.orderedClips[2].id)
        XCTAssertEqual(seconds(model.totalDuration), 10, accuracy: 0.001)
        XCTAssertEqual(repository.updateCount, 1, "one batch = one write")
        XCTAssertEqual(model.undoStack.count, 1, "one batch = one history entry")
        XCTAssertEqual(Array(model.orderedClips.prefix(2).map(\.id)), ids)
    }

    func testPickerCancelChangesNothing() async throws {
        let harness = makeAddHarness(script: .cancel)
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        model.select(ids[1])
        let before = model.project

        let added2 = await model.addClips()
        XCTAssertEqual(added2, 0)
        XCTAssertEqual(model.project, before)
        XCTAssertEqual(model.selectedClipID, ids[1])
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
        XCTAssertNil(model.editorMessage, "cancel is silent")
        XCTAssertTrue(mediaFiles(harness.root, projectID: before.id).isEmpty, "no Project-owned media")
        XCTAssertFalse(model.isAddingClips)
    }

    func testOneNonReadyItemRejectsWholeBatch() async throws {
        let ready = try await TestMediaFixtures.shared.portrait(seconds: 2, name: "add-ready")
        let tooLong = try await TestMediaFixtures.shared.portrait(seconds: 7, name: "add-long")
        let harness = makeAddHarness(script: .fixtures([ready, tooLong]))
        defer { harness.cleanup() }
        let (model, repository, _) = try makeAddEditor(harness: harness)
        let before = model.project

        let added3 = await model.addClips()
        XCTAssertEqual(added3, 0)
        XCTAssertEqual(model.project, before, "all-or-nothing")
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
        XCTAssertEqual(model.editorMessage, .addRequiresImportPreparation(.tooLong))
        XCTAssertTrue(mediaFiles(harness.root, projectID: before.id).isEmpty, "nothing materialised")
    }

    func testTransferFailureAndInvalidMediaLeaveProjectUnchanged() async throws {
        let failing = makeAddHarness(script: .fail)
        defer { failing.cleanup() }
        let (model, repository, _) = try makeAddEditor(harness: failing)
        let before = model.project
        let added4 = await model.addClips()
        XCTAssertEqual(added4, 0)
        XCTAssertEqual(model.project, before)
        XCTAssertEqual(model.editorMessage, .addFailed)
        XCTAssertEqual(repository.updateCount, 0)

        let corrupt = makeAddHarness(script: .fixtures([try await TestMediaFixtures.shared.corrupt()]))
        defer { corrupt.cleanup() }
        let (model2, repository2, _) = try makeAddEditor(harness: corrupt)
        let added5 = await model2.addClips()
        XCTAssertEqual(added5, 0)
        XCTAssertEqual(model2.editorMessage, .addInvalidMedia)
        XCTAssertEqual(repository2.updateCount, 0)
        XCTAssertFalse(model2.canUndo)
        XCTAssertTrue(mediaFiles(corrupt.root, projectID: model2.project.id).isEmpty)
    }

    func testInsufficientStorageRejectsBatch() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]), storage: .insufficient(requiredBytes: 1, usableBytes: 0))
        defer { harness.cleanup() }
        let (model, repository, _) = try makeAddEditor(harness: harness)
        let added6 = await model.addClips()
        XCTAssertEqual(added6, 0)
        XCTAssertEqual(model.editorMessage, .addImportStorageInsufficient, "selection-time C0 refusal uses R4 §4")
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertTrue(mediaFiles(harness.root, projectID: model.project.id).isEmpty)
    }

    func testPersistenceFailureRollsBackTheModelAndPreservesTheNewMedia() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        // A pre-existing Project-owned file that must survive the failed Add untouched.
        let existingPath = try RelativeMediaPath("Projects/\(model.project.id.uuidString)/Media/existing.mov")
        let existingURL = await harness.store.url(for: existingPath)
        try FileManager.default.createDirectory(at: existingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: existingURL)
        model.select(ids[1])
        let before = model.project
        repository.updateFails = true

        let added7 = await model.addClips()
        XCTAssertEqual(added7, 0)

        XCTAssertEqual(model.project, before)
        XCTAssertEqual(model.selectedClipID, ids[1])
        XCTAssertFalse(model.canUndo, "no history entry")
        XCTAssertEqual(model.editorMessage, .addNotSaved, "P6 acknowledgement-only copy")
        XCTAssertEqual(model.editorMessage?.title, "영상을 추가하지 못했어요")
        XCTAssertEqual(model.editorMessage?.message, "프로젝트에 변경사항이 저장되지 않았어요.")
        XCTAssertEqual(try repository.project(id: before.id), before)
        // ADR-050 050-D D8.0: after a save attempt the new file is preserved, never discarded.
        let files = mediaFiles(harness.root, projectID: before.id)
        XCTAssertEqual(files.count, 2, "the new file is preserved")
        XCTAssertTrue(files.contains("existing.mov"), "the existing one is kept")
    }

    func testAddIsRefusedWhileDraggingOrCommitting() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        model.beginReorder(clipID: ids[0])
        XCTAssertFalse(model.canAddClips)
        let added8 = await model.addClips()
        XCTAssertEqual(added8, 0)
        XCTAssertEqual(harness.selector.selectionCount, 0, "picker never presented")
        model.cancelReorder()
        XCTAssertTrue(model.canAddClips)
        XCTAssertEqual(repository.updateCount, 0)
        let noAcquisition = ProjectEditorModel(project: model.project, repository: repository, thumbnails: FakeClipThumbnailProvider())
        XCTAssertFalse(noAcquisition.supportsAddingClips)
        let added9 = await noAcquisition.addClips()
        XCTAssertEqual(added9, 0)
    }

    func testMutationsAreRefusedWhileAddIsInFlight() async throws {
        // A selector that reports the model's state while the picker is "open".
        @MainActor final class ProbingSelector: ProjectMediaSelecting {
            var probe: (() async -> Void)?
            func selectVideos(into workspace: ProjectMediaWorkspace, store: any ProjectMediaStoring, admission: any ProjectStorageGating) async -> ProjectMediaSelectionOutcome {
                await probe?(); return .cancelled
            }
        }
        let root = TestSupport.temporaryRoot("editor-add-probe"); defer { try? FileManager.default.removeItem(at: root) }
        let store = ProjectMediaStore(root: root)
        let selector = ProbingSelector()
        let acquisition = EditorClipAcquisition(mediaStore: store, mediaSelector: selector, storageGate: FakeProjectStorageGate(), appender: ProjectClipAppendCoordinator(mediaStore: store, validator: Phase5ReadyMediaValidator(inspector: FakeProjectMediaInspector(.ready())), storage: FakeProjectStorageGate()), lifecycle: ProjectLifecycleOperationGate())
        let repository = FailableProjectRepository()
        let project = try makeProject(clipSeconds: [2, 3])
        try repository.create(project)
        let model = ProjectEditorModel(project: project, repository: repository, thumbnails: FakeClipThumbnailProvider(), acquisition: acquisition)
        await model.deleteClip(id: project.clips[1].id)
        var observed: [Bool] = []
        selector.probe = {
            observed = [model.isAddingClips, model.canUndo, model.canRedo, model.canDeleteSelectedClip, model.canAddClips,
                        model.beginReorder(clipID: project.clips[0].id)]
            // The real entry points, called while the Add transaction is in flight.
            observed.append(await model.deleteSelectedClip())
            observed.append(await model.undo())
            observed.append(await model.moveClipLater(id: project.clips[0].id) != nil)
        }
        let added10 = await model.addClips()
        XCTAssertEqual(added10, 0)
        XCTAssertEqual(observed, [true, false, false, false, false, false, false, false, false], "nothing may race the Add batch")
        XCTAssertFalse(model.isAddingClips)
        XCTAssertTrue(model.canUndo)
        XCTAssertEqual(repository.updateCount, 1)
    }

    func testUndoAddKeepsClipDurableInactiveAndRedoRestoresSameClip() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        model.select(ids[1])
        let added11 = await model.addClips()
        XCTAssertEqual(added11, 1)
        let c = model.orderedClips[2]
        let projectID = model.project.id

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(seconds(model.totalDuration), 5, accuracy: 0.001)
        XCTAssertEqual(model.selectedClipID, ids[1], "pre-Add selection restored")
        XCTAssertEqual(model.project.deletedClips.map(\.id), [c.id], "C stays durable, inactive")
        XCTAssertEqual(model.project.deletedClips[0].mediaRelativePath, c.mediaRelativePath)
        XCTAssertEqual(model.project.deletedClips[0].deletion?.originalIndex, 2)
        XCTAssertEqual(model.project.deletedClips[0].deletion?.previousClipID, ids[1])
        let exists2 = await harness.store.fileExists(c.mediaRelativePath)
        XCTAssertTrue(exists2, "media never deleted on Undo")
        XCTAssertEqual(mediaFiles(harness.root, projectID: projectID), ["\(c.id.uuidString).mov"])
        let stored = try XCTUnwrap(try repository.project(id: projectID))
        XCTAssertEqual(stored.clips.map(\.id), ids)
        XCTAssertEqual(stored.deletedClips.map(\.id), [c.id])
        XCTAssertEqual(repository.updateCount, 2)
        XCTAssertTrue(model.canRedo); XCTAssertEqual(model.redoTarget, .add)

        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), ids + [c.id], "same UUID back")
        XCTAssertEqual(model.orderedClips[2], c, "same path, kind, durations, trim, framing, createdAt; no deletion state")
        XCTAssertTrue(model.project.deletedClips.isEmpty, "pending state cleared")
        XCTAssertEqual(model.selectedClipID, c.id, "post-Add selection restored")
        XCTAssertEqual(seconds(model.totalDuration), 7, accuracy: 0.001)
        XCTAssertEqual(harness.selector.selectionCount, 1, "no picker, no transfer on Redo")
        XCTAssertEqual(mediaFiles(harness.root, projectID: projectID), ["\(c.id.uuidString).mov"], "no recopy")
        XCTAssertEqual(repository.updateCount, 3)
        XCTAssertEqual(model.project.durableClips.count, 3)

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.project.deletedClips.map(\.id), [c.id])
        XCTAssertEqual(model.project.deletedClips[0].mediaRelativePath, c.mediaRelativePath)
    }

    func testUndoRedoOfMultiSelectAddMovesWholeBatch() async throws {
        let a = try await TestMediaFixtures.shared.portrait(seconds: 2, name: "batch-a")
        let b = try await TestMediaFixtures.shared.portrait(seconds: 3, name: "batch-b")
        let harness = makeAddHarness(script: .fixtures([a, b]))
        defer { harness.cleanup() }
        let (model, _, ids) = try makeAddEditor(harness: harness)
        let added12 = await model.addClips()
        XCTAssertEqual(added12, 2)
        let added = Array(model.orderedClips.suffix(2))

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertEqual(model.orderedClips.map(\.id), ids, "both removed together")
        XCTAssertEqual(Set(model.project.deletedClips.map(\.id)), Set(added.map(\.id)))
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.orderedClips.map(\.id), ids + added.map(\.id), "both return together, in order")
        XCTAssertEqual(Array(model.orderedClips.suffix(2)), added)
        XCTAssertTrue(model.project.deletedClips.isEmpty)
    }

    func testNewEditAfterUndoAddClearsRedoAndKeepsClipPending() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        let added13 = await model.addClips()
        XCTAssertEqual(added13, 1)
        let c = model.orderedClips[2]
        await XCTAssertTrueAsync(await model.undo())
        XCTAssertTrue(model.canRedo)

        model.beginReorder(clipID: ids[1]); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // B A
        XCTAssertFalse(model.canRedo, "abandoned Add future discarded")
        XCTAssertEqual(model.orderedClips.map(\.id), [ids[1], ids[0]])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [c.id], "C stays durable pending")
        let exists3 = await harness.store.fileExists(c.mediaRelativePath)
        XCTAssertTrue(exists3)
        XCTAssertEqual(try repository.project(id: model.project.id)?.deletedClips.map(\.id), [c.id])
        await XCTAssertTrueAsync(await model.undo())   // undo reorder → A B, C still pending
        XCTAssertEqual(model.orderedClips.map(\.id), ids)
        XCTAssertEqual(model.project.deletedClips.map(\.id), [c.id])
    }

    func testAddThenReorderUndoesChronologically() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, _, ids) = try makeAddEditor(harness: harness)
        let (a, b) = (ids[0], ids[1])
        let added14 = await model.addClips()
        XCTAssertEqual(added14, 1)
        let c = model.orderedClips[2].id
        model.beginReorder(clipID: c); model.previewReorder(toIndex: 0); _ = await model.commitReorder()?.value   // C A B
        XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])

        await XCTAssertTrueAsync(await model.undo()); XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        await XCTAssertTrueAsync(await model.undo()); XCTAssertEqual(model.orderedClips.map(\.id), [a, b])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [c])
        await XCTAssertTrueAsync(await model.redo()); XCTAssertEqual(model.orderedClips.map(\.id), [a, b, c])
        XCTAssertTrue(model.project.deletedClips.isEmpty)
        await XCTAssertTrueAsync(await model.redo()); XCTAssertEqual(model.orderedClips.map(\.id), [c, a, b])
    }

    func testDeleteThenAddAndAddThenDeleteUndoRedoChronologically() async throws {
        let a1 = try await TestMediaFixtures.shared.portrait(seconds: 2, name: "chron-a")
        let b1 = try await TestMediaFixtures.shared.portrait(seconds: 3, name: "chron-b")
        let harness = makeAddHarness(script: .fixtures([a1, b1]))
        defer { harness.cleanup() }
        let (model, _, ids) = try makeAddEditor(harness: harness)
        let (a, b) = (ids[0], ids[1])
        await model.deleteClip(id: b)                                   // A
        let added15 = await model.addClips()
        XCTAssertEqual(added15, 2)                 // A C D
        let (c, d) = (model.orderedClips[1].id, model.orderedClips[2].id)
        XCTAssertEqual(model.orderedClips.map(\.id), [a, c, d])

        await XCTAssertTrueAsync(await model.undo()); XCTAssertEqual(model.orderedClips.map(\.id), [a])
        XCTAssertEqual(Set(model.project.deletedClips.map(\.id)), Set([b, c, d]))
        await XCTAssertTrueAsync(await model.undo()); XCTAssertEqual(model.orderedClips.map(\.id), [a, b])
        XCTAssertEqual(Set(model.project.deletedClips.map(\.id)), Set([c, d]), "undone-Add clips stay durable")
        await XCTAssertTrueAsync(await model.redo()); XCTAssertEqual(model.orderedClips.map(\.id), [a])
        await XCTAssertTrueAsync(await model.redo()); XCTAssertEqual(model.orderedClips.map(\.id), [a, c, d])
        XCTAssertEqual(model.project.deletedClips.map(\.id), [b])
        XCTAssertEqual(model.orderedClips[1].id, c); XCTAssertEqual(model.orderedClips[2].id, d)

        // Inverse: Add then Delete A → Undo Delete first, then Undo Add.
        harness.selector.script = .fixtures([a1])
        let (model2, _, ids2) = try makeAddEditor(harness: harness)
        let added16 = await model2.addClips()
        XCTAssertEqual(added16, 1)
        let e = model2.orderedClips[2].id
        await model2.deleteClip(id: ids2[0])                            // B E
        XCTAssertEqual(model2.orderedClips.map(\.id), [ids2[1], e])
        await XCTAssertTrueAsync(await model2.undo()); XCTAssertEqual(model2.orderedClips.map(\.id), [ids2[0], ids2[1], e])
        await XCTAssertTrueAsync(await model2.undo()); XCTAssertEqual(model2.orderedClips.map(\.id), ids2)
        XCTAssertEqual(model2.project.deletedClips.map(\.id), [e])
        await XCTAssertTrueAsync(await model2.redo()); XCTAssertEqual(model2.orderedClips.map(\.id), ids2 + [e])
        await XCTAssertTrueAsync(await model2.redo()); XCTAssertEqual(model2.orderedClips.map(\.id), [ids2[1], e])
    }

    func testFailedUndoOrRedoOfAddLeavesStateAndStacksUnchanged() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, _) = try makeAddEditor(harness: harness)
        let added17 = await model.addClips()
        XCTAssertEqual(added17, 1)
        let afterAdd = model.project, stacks = (model.undoStack, model.redoStack)
        repository.updateFails = true
        await XCTAssertFalseAsync(await model.undo())
        XCTAssertEqual(model.project, afterAdd); XCTAssertEqual(model.undoStack, stacks.0); XCTAssertEqual(model.redoStack, stacks.1)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        repository.updateFails = false; model.editorMessage = nil
        await XCTAssertTrueAsync(await model.undo())
        let afterUndo = model.project, stacks2 = (model.undoStack, model.redoStack)
        repository.updateFails = true
        await XCTAssertFalseAsync(await model.redo())
        XCTAssertEqual(model.project, afterUndo); XCTAssertEqual(model.undoStack, stacks2.0); XCTAssertEqual(model.redoStack, stacks2.1)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(mediaFiles(harness.root, projectID: model.project.id).count, 1, "media untouched throughout")
    }

    func testReopenAfterUndoAddKeepsClipAbsentDurableAndHistoryEmpty() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let (model, repository, ids) = try makeAddEditor(harness: harness)
        let added18 = await model.addClips()
        XCTAssertEqual(added18, 1)
        let c = model.orderedClips[2]
        await XCTAssertTrueAsync(await model.undo())

        let stored = try XCTUnwrap(try repository.project(id: model.project.id))
        let reopened = ProjectEditorModel(project: stored, repository: repository, thumbnails: FakeClipThumbnailProvider(), acquisition: harness.acquisition)
        XCTAssertEqual(reopened.orderedClips.map(\.id), ids, "added clip absent")
        XCTAssertFalse(reopened.canUndo); XCTAssertFalse(reopened.canRedo)
        XCTAssertEqual(reopened.project.deletedClips.map(\.id), [c.id], "still durable, pending cleanup")
        let exists4 = await harness.store.fileExists(c.mediaRelativePath)
        XCTAssertTrue(exists4, "media retained")
        XCTAssertEqual(seconds(reopened.totalDuration), 5, accuracy: 0.001)
    }

    func testAddIntoEmptyProjectAndThumbnailsForNewClipsOnly() async throws {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let harness = makeAddHarness(script: .fixtures([fixture]))
        defer { harness.cleanup() }
        let provider = FakeClipThumbnailProvider()
        let repository = FailableProjectRepository()
        let empty = try VlogProject(orientation: .portrait9x16)
        try repository.create(empty)
        let model = ProjectEditorModel(project: empty, repository: repository, thumbnails: provider, acquisition: harness.acquisition)
        XCTAssertNil(model.selectedClipID)
        await model.loadThumbnails(displayScale: 2)
        let initialRequests = await provider.requests
        XCTAssertEqual(initialRequests.count, 0)

        let added19 = await model.addClips()
        XCTAssertEqual(added19, 1)
        let c = model.orderedClips[0]
        XCTAssertEqual(model.selectedClipID, c.id)
        XCTAssertEqual(seconds(model.totalDuration), 2, accuracy: 0.001)
        await model.loadThumbnails(displayScale: 2)
        let requests = await provider.requests
        XCTAssertEqual(requests.map(\.clipID), [c.id], "only the new clip is requested")
        let requestC = requests[0]

        await XCTAssertTrueAsync(await model.undo())
        XCTAssertTrue(model.orderedClips.isEmpty)
        XCTAssertNil(model.selectedClipID, "no previous selection → nil")
        XCTAssertNil(model.currentThumbnailRequest(for: c.id))
        model.applyThumbnailResult(.success(SyntheticThumbnailImage.make(seed: 1, size: CGSize(width: 4, height: 8))), for: requestC)
        await XCTAssertTrueAsync(await model.redo())
        XCTAssertEqual(model.currentThumbnailRequest(for: c.id), requestC, "same identity → cache reuse")
        await model.loadThumbnails(displayScale: 2)
        let finalRequests = await provider.requests
        XCTAssertEqual(finalRequests.count, 1, "no regeneration after Redo")
    }

    private func waitUntil(timeout: TimeInterval = 2, _ condition: @escaping @MainActor () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline { try? await Task.sleep(for: .milliseconds(5)) }
        XCTAssertTrue(condition(), "condition not met within \(timeout)s")
    }
}
