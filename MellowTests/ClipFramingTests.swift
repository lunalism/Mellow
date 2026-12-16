import AVFoundation
import SwiftData
import XCTest
@testable import Mellow

/// Phase 7 Framing (owner-approved Option C-1, 2026-12-16): the crop geometry and its direct manipulations, the one
/// Trim + Framing draft of the edit mode (switching tools, Reset, `완료` once, `취소`, failure, Undo / Redo, relaunch),
/// thumbnails, and the rendered composition crop.
final class ClipFramingGeometryTests: XCTestCase {
    private let portrait = CGSize(width: 1080, height: 1920)
    private let threeFour = CGSize(width: 1080, height: 1440)
    private let aspect: CGFloat = 9.0 / 16.0

    private func geometry(_ size: CGSize) -> ClipFramingGeometry { ClipFramingGeometry(sourceSize: size, outputAspect: aspect)! }

    private func assertRect(_ rect: CGRect, _ expected: CGRect, accuracy: CGFloat = 0.01, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(rect.minX, expected.minX, accuracy: accuracy, "minX " + message, file: file, line: line)
        XCTAssertEqual(rect.minY, expected.minY, accuracy: accuracy, "minY " + message, file: file, line: line)
        XCTAssertEqual(rect.width, expected.width, accuracy: accuracy, "width " + message, file: file, line: line)
        XCTAssertEqual(rect.height, expected.height, accuracy: accuracy, "height " + message, file: file, line: line)
    }

    private func assertInside(_ rect: CGRect, _ geometry: ClipFramingGeometry, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(rect.minX, -0.001, file: file, line: line)
        XCTAssertGreaterThanOrEqual(rect.minY, -0.001, file: file, line: line)
        XCTAssertLessThanOrEqual(rect.maxX, geometry.sourceSize.width + 0.001, file: file, line: line)
        XCTAssertLessThanOrEqual(rect.maxY, geometry.sourceSize.height + 0.001, file: file, line: line)
        XCTAssertEqual(rect.width / rect.height, aspect, accuracy: 0.0001, "9:16 kept", file: file, line: line)
    }

    // MARK: Default centred Fill + Crop

    func testDefaultIsTheCentredFillCropForNativeAndWiderPortraitSources() {
        assertRect(geometry(portrait).defaultRect, CGRect(origin: .zero, size: portrait), "native 9:16 = whole frame")
        // 3:4: full height, 810 wide, centred (135 each side).
        assertRect(geometry(threeFour).defaultRect, CGRect(x: 135, y: 0, width: 810, height: 1440))
        XCTAssertNil(geometry(threeFour).framing(for: geometry(threeFour).defaultRect), "the default stores no framing")
        XCTAssertTrue(geometry(threeFour).isSame(nil, ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 1)))
    }

    /// The crop is exactly the presentation region the composition puts on the canvas (no transform applied twice).
    func testRectMatchesTheCompositionTransformForEveryFraming() {
        let canvas = CGSize(width: 1080, height: 1920)
        let framings: [ClipFraming?] = [nil, ClipFraming(normalizedCenterX: 0.2, normalizedCenterY: 0.7, scale: 1.7),
                                        ClipFraming(normalizedCenterX: 0.9, normalizedCenterY: 0.1, scale: 3.25),
                                        ClipFraming(normalizedCenterX: 0, normalizedCenterY: 1, scale: 1)]
        for size in [portrait, threeFour, CGSize(width: 720, height: 1280)] {
            for framing in framings {
                let transform = PreviewCanvasGeometry.transform(naturalSize: size, preferredTransform: .identity, canvas: canvas, framing: framing)
                let visible = CGRect(origin: .zero, size: canvas).applying(transform.inverted())
                assertRect(geometry(size).rect(for: framing), visible, accuracy: 0.05, "\(size) \(String(describing: framing))")
            }
        }
    }

    func testFramingRoundTripsThroughTheRectangle() {
        let g = geometry(threeFour)
        let framing = ClipFraming(normalizedCenterX: 0.31, normalizedCenterY: 0.62, scale: 2.4)
        let rect = g.rect(for: framing)
        let back = try! XCTUnwrap(g.framing(for: rect))
        XCTAssertEqual(back.normalizedCenterX, 0.31, accuracy: 1e-9)
        XCTAssertEqual(back.normalizedCenterY, 0.62, accuracy: 1e-9)
        XCTAssertEqual(back.scale, 2.4, accuracy: 1e-9)
    }

    // MARK: Move

    func testMoveFollowsTheTranslationAndStopsAtTheSourceEdges() {
        let g = geometry(threeFour)
        let start = g.defaultRect
        assertRect(g.moved(start, by: CGSize(width: -50, height: 0)), start.offsetBy(dx: -50, dy: 0))
        assertRect(g.moved(start, by: CGSize(width: -999, height: 0)), CGRect(x: 0, y: 0, width: 810, height: 1440), "clamped left")
        assertRect(g.moved(start, by: CGSize(width: 999, height: 500)), CGRect(x: 270, y: 0, width: 810, height: 1440), "clamped right, no vertical room")
        let zoomed = g.rect(for: ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 2))
        let moved = g.moved(zoomed, by: CGSize(width: 9999, height: 9999))
        XCTAssertEqual(moved.maxX, 1080, accuracy: 0.01)
        XCTAssertEqual(moved.maxY, 1440, accuracy: 0.01)
        assertInside(moved, g)
    }

    // MARK: Corner resize

    func testEveryCornerResizesWithTheOppositeCornerAnchoredAndTheAspectKept() {
        let g = geometry(portrait)
        let start = g.rect(for: ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 2))   // 540 × 960 at 270, 480
        // Along the diagonal toward the anchor by 90 × 160: exactly 90 narrower.
        let shrinkBy = CGFloat(90), down = shrinkBy * 16 / 9
        let cases: [(ClipFramingGeometry.Corner, CGSize, CGPoint)] = [
            (.topLeading, CGSize(width: shrinkBy, height: down), CGPoint(x: start.maxX, y: start.maxY)),
            (.topTrailing, CGSize(width: -shrinkBy, height: down), CGPoint(x: start.minX, y: start.maxY)),
            (.bottomLeading, CGSize(width: shrinkBy, height: -down), CGPoint(x: start.maxX, y: start.minY)),
            (.bottomTrailing, CGSize(width: -shrinkBy, height: -down), CGPoint(x: start.minX, y: start.minY)),
        ]
        for (corner, translation, anchor) in cases {
            let resized = g.resized(start, corner: corner, by: translation)
            XCTAssertEqual(resized.width, start.width - shrinkBy, accuracy: 0.01, "\(corner)")
            assertInside(resized, g)
            let anchored: CGPoint
            switch corner {
            case .topLeading: anchored = CGPoint(x: resized.maxX, y: resized.maxY)
            case .topTrailing: anchored = CGPoint(x: resized.minX, y: resized.maxY)
            case .bottomLeading: anchored = CGPoint(x: resized.maxX, y: resized.minY)
            case .bottomTrailing: anchored = CGPoint(x: resized.minX, y: resized.minY)
            }
            XCTAssertEqual(anchored.x, anchor.x, accuracy: 0.01, "\(corner) anchor x")
            XCTAssertEqual(anchored.y, anchor.y, accuracy: 0.01, "\(corner) anchor y")
            // Growing outward the same way grows it, still anchored.
            let grown = g.resized(start, corner: corner, by: CGSize(width: -translation.width, height: -translation.height))
            XCTAssertEqual(grown.width, start.width + shrinkBy, accuracy: 0.01, "\(corner) grows")
            // A purely horizontal drag inward also shrinks it (projected onto the diagonal), still anchored.
            let sideways = g.resized(start, corner: corner, by: CGSize(width: translation.width, height: 0))
            XCTAssertLessThan(sideways.width, start.width - 1, "\(corner) horizontal drag resizes")
            assertInside(sideways, g)
        }
    }

    func testResizeNeverInvertsAndStopsAtTheMinimumAndTheSource() {
        let g = geometry(portrait)
        let start = g.rect(for: ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 2))
        // Dragging the bottom-trailing corner far past the anchor: the minimum, never a flipped rectangle.
        let crossed = g.resized(start, corner: .bottomTrailing, by: CGSize(width: -5000, height: -5000))
        XCTAssertEqual(crossed.width, ClipFramingGeometry.minimumCropWidth, accuracy: 0.01)
        XCTAssertEqual(crossed.minX, start.minX, accuracy: 0.01, "still anchored at the top-leading corner")
        XCTAssertEqual(crossed.minY, start.minY, accuracy: 0.01)
        // Dragging outward far: bounded by the source from the anchor.
        let huge = g.resized(start, corner: .bottomTrailing, by: CGSize(width: 5000, height: 5000))
        assertInside(huge, g)
        XCTAssertEqual(huge.minX, start.minX, accuracy: 0.01)
        XCTAssertEqual(huge.maxX, 1080, accuracy: 0.01, "stops at the source edge")
        // A vertical drag resizes too, continuously (small moves make small changes).
        let vertical = g.resized(start, corner: .bottomTrailing, by: CGSize(width: 0, height: -160))
        XCTAssertLessThan(vertical.height, start.height - 100)
        XCTAssertEqual(vertical.minY, start.minY, accuracy: 0.01)
        let nudge = g.resized(start, corner: .bottomTrailing, by: CGSize(width: 1, height: 1))
        XCTAssertEqual(nudge.width, start.width, accuracy: 2, "no jump at the start of a resize")
    }

    // MARK: Pinch

    func testPinchZoomsAroundTheFocusContinuouslyAndClamps() {
        let g = geometry(portrait)
        let start = g.defaultRect
        let focus = CGPoint(x: 300, y: 600)
        let zoomed = g.zoomed(start, by: 1.5, around: focus)
        XCTAssertEqual(zoomed.width, 720, accuracy: 0.01, "1.5× magnification")
        // The focus keeps its relative position inside the crop.
        XCTAssertEqual((focus.x - zoomed.minX) / zoomed.width, (focus.x - start.minX) / start.width, accuracy: 0.0001)
        XCTAssertEqual((focus.y - zoomed.minY) / zoomed.height, (focus.y - start.minY) / start.height, accuracy: 0.0001)
        // Continuous: any factor, no presets.
        XCTAssertEqual(g.zoomed(start, by: 1.37, around: focus).width, 1080 / 1.37, accuracy: 0.01)
        // Clamped: at most `maximumScale`, at least the fill.
        XCTAssertEqual(g.zoomed(start, by: 100, around: focus).width, ClipFramingGeometry.minimumCropWidth, accuracy: 0.01)
        XCTAssertEqual(g.maximumScale, 6, accuracy: 0.0001, "1080 px fill / 180 px minimum")
        assertRect(g.zoomed(zoomed, by: 0.1, around: focus), g.defaultRect, "zooming out never passes the fill")
        assertInside(g.zoomed(start, by: 2, around: CGPoint(x: 1080, y: 1920)), g)
    }

    func testMinimumCropIsTheTechnicalBoundAndSmallSourcesStillWork() {
        XCTAssertEqual(geometry(CGSize(width: 720, height: 1280)).maximumScale, 4, accuracy: 0.0001)
        let tiny = geometry(CGSize(width: 90, height: 160))
        XCTAssertEqual(tiny.minimumWidth, 90, "never larger than the fill")
        XCTAssertEqual(tiny.maximumScale, 1)
        XCTAssertEqual(tiny.clamped(CGRect(x: 0, y: 0, width: 1, height: 1)).width, 90)
    }

    // MARK: Guides

    func testCentreGuidesDetectEachAxisAndBoth() {
        let g = geometry(threeFour)
        let zoomed = g.rect(for: ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 2))
        XCTAssertTrue(g.centring(of: zoomed, tolerance: 1) == (true, true), "both guides")
        XCTAssertTrue(g.centring(of: zoomed.offsetBy(dx: 30, dy: 0), tolerance: 1) == (false, true), "only vertical centring")
        XCTAssertTrue(g.centring(of: zoomed.offsetBy(dx: 0, dy: -30), tolerance: 1) == (true, false), "only horizontal centring")
        XCTAssertTrue(g.centring(of: zoomed.offsetBy(dx: 30, dy: 30), tolerance: 1) == (false, false))
        // The gentle move magnet lands exactly on centre only within its small tolerance.
        let near = g.snappedToCentre(zoomed.offsetBy(dx: 3, dy: 40), tolerance: 4)
        XCTAssertEqual(near.midX, 540, accuracy: 0.0001)
        XCTAssertEqual(near.midY, zoomed.midY + 40, accuracy: 0.0001, "the other axis stays free")
        let far = g.snappedToCentre(zoomed.offsetBy(dx: 12, dy: 0), tolerance: 4)
        XCTAssertEqual(far.midX, 552, accuracy: 0.0001, "no aggressive snapping")
    }
}

// MARK: - Edit mode draft

@MainActor
final class ClipFramingEditorTests: XCTestCase {
    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }
    nonisolated private static let nineClips: [Int64] = [2260, 2399, 1800, 2399, 2260, 1800, 2399, 2260, 1900]

    private func makeProject(_ durations: [Int64] = nineClips, framing: ClipFraming? = nil) throws -> VlogProject {
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), framing: index == 0 ? framing : nil, sortOrder: index)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func makeEditor(_ project: VlogProject, repository: (any ProjectRepository)? = nil, trimMedia: (any ClipTrimMediaProviding)? = nil,
                            thumbnails: FakeClipThumbnailProvider = FakeClipThumbnailProvider()) throws -> (ProjectEditorModel, FailableProjectRepository) {
        let failable = FailableProjectRepository(inner: repository)
        try failable.create(project)
        return (ProjectEditorModel(project: project, repository: failable, thumbnails: thumbnails, trimMedia: trimMedia), failable)
    }

    private func zoomedCrop(_ model: ProjectEditorModel) throws -> CGRect {
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        return geometry.moved(geometry.zoomed(geometry.defaultRect, by: 2, around: CGPoint(x: 540, y: 960)), by: CGSize(width: -100, height: 200))
    }

    func testFramingOnlyCommitChangesNoDurationTrimOrEditableEnd() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        let fifth = project.clips[4]
        model.select(fifth.id)
        model.beginEditing()
        model.selectEditTool(.framing)
        XCTAssertEqual(model.editSession?.tool, .framing)
        XCTAssertFalse(model.editSession?.canResetFraming ?? true, "default: 초기화 disabled")
        model.setCropRect(try zoomedCrop(model))
        XCTAssertTrue(model.editSession?.hasFramingChanges == true)
        XCTAssertFalse(model.editSession?.hasTrimChanges ?? true)
        XCTAssertFalse(model.canDeleteEditingClip, "삭제 disabled with a framing draft")
        XCTAssertTrue(model.editSession?.canResetFraming == true)
        XCTAssertEqual(repository.updateCount, 0, "a draft only")

        let committed = await model.commitEditing()
        XCTAssertTrue(committed)
        XCTAssertEqual(repository.updateCount, 1, "one write")
        let clip = try XCTUnwrap(model.project.clips.first { $0.id == fifth.id })
        let framing = try XCTUnwrap(clip.framing)
        XCTAssertEqual(framing.scale, 2, accuracy: 1e-9)
        XCTAssertEqual(clip.trimStart, fifth.trimStart)
        XCTAssertEqual(clip.trimDuration, fifth.trimDuration)
        XCTAssertNil(clip.editableEnd, "framing never records editableEnd")
        XCTAssertEqual(clip.sourceDuration, fifth.sourceDuration)
        XCTAssertTrue(model.totalDuration.isSameTime(as: project.totalDuration), "project duration unchanged")
        XCTAssertEqual(model.orderedClips.map(\.id), project.clips.map(\.id))
        XCTAssertEqual(model.undoTarget, .framing)
        XCTAssertEqual(try repository.project(id: project.id)?.clips.first { $0.id == fifth.id }, clip, "persisted as published")
        for other in project.clips where other.id != fifth.id {
            XCTAssertEqual(model.project.clips.first { $0.id == other.id }, other, "other Clips untouched")
        }
    }

    func testTrimOnlyCommitKeepsAnExistingFraming() async throws {
        let framing = ClipFraming(normalizedCenterX: 0.4, normalizedCenterY: 0.6, scale: 1.5)
        let project = try makeProject([1800, 1200], framing: framing)
        let (model, _) = try makeEditor(project)
        model.beginEditing()
        XCTAssertEqual(model.editSession?.framing, framing, "the committed framing is the draft's start")
        model.moveTrimStart(toSeconds: 0.5)
        XCTAssertFalse(model.editSession?.hasFramingChanges ?? true)
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].framing, framing)
        XCTAssertEqual(model.undoTarget, .trim)
    }

    func testSwitchingToolsKeepsBothDraftsAndDoneCommitsBothOnceAsOneEntry() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        let fifth = project.clips[4].id
        model.select(fifth)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.moveTrimEnd(toSeconds: 3.2)
        model.selectEditTool(.framing)
        let crop = try zoomedCrop(model)
        model.setCropRect(crop)
        model.selectEditTool(.trim)
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: time(300)) == true, "Trim draft kept")
        model.selectEditTool(.framing)
        XCTAssertTrue(model.editSession?.hasFramingChanges == true, "Framing draft kept")

        let committed = await model.commitEditing()
        XCTAssertTrue(committed)
        XCTAssertEqual(repository.updateCount, 1, "one write for both")
        let clip = try XCTUnwrap(model.project.clips.first { $0.id == fifth })
        XCTAssertTrue(clip.trimStart.isSameTime(as: time(300)))
        XCTAssertTrue(clip.trimDuration.isSameTime(as: time(1620)))
        XCTAssertEqual(clip.editableEnd, time(2260))
        XCTAssertEqual(try XCTUnwrap(clip.framing).scale, 2, accuracy: 1e-9)
        XCTAssertEqual(model.undoTarget, .clipEdit)

        // One Undo restores both; one Redo re-applies both.
        _ = await model.undo()
        XCTAssertEqual(model.project.clips.first { $0.id == fifth }, project.clips[4])
        XCTAssertFalse(model.canUndo, "a single history entry")
        _ = await model.redo()
        XCTAssertEqual(model.project.clips.first { $0.id == fifth }, clip)
        XCTAssertEqual(try repository.project(id: project.id)?.clips.first { $0.id == fifth }, clip)
    }

    func testResetRestoresTheDefaultAndPreservesTheTrimDraft() throws {
        let project = try makeProject([1800, 1200], framing: ClipFraming(normalizedCenterX: 0.3, normalizedCenterY: 0.3, scale: 2))
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.selectEditTool(.framing)
        XCTAssertTrue(model.editSession?.canResetFraming == true)
        model.resetFraming()
        XCTAssertNil(model.editSession?.framing, "default centred Fill + Crop")
        XCTAssertFalse(model.editSession?.canResetFraming ?? true, "disabled at the default")
        XCTAssertTrue(model.editSession?.hasFramingChanges == true, "differs from the committed framing")
        XCTAssertTrue(model.editSession?.selection?.start.isSameTime(as: time(300)) == true, "Trim draft preserved")
        XCTAssertEqual(repository.updateCount, 0, "a draft operation until 완료")
        XCTAssertEqual(model.project, project)
    }

    func testCancelDiscardsBothDraftsWithoutWriting() throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimEnd(toSeconds: 1)
        model.selectEditTool(.framing)
        model.setCropRect(try zoomedCrop(model))
        model.cancelEditing()
        XCTAssertNil(model.editSession)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
        model.beginEditing()
        XCTAssertNil(model.editSession?.framing)
        XCTAssertEqual(model.editSession?.tool, .trim, "a new session starts on 길이 조절")
    }

    func testMovingBackToTheCommittedCropIsNoChange() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.framing)
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        model.setCropRect(geometry.zoomed(geometry.defaultRect, by: 1.3, around: .zero))
        model.setCropRect(geometry.defaultRect)
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        XCTAssertTrue(model.canDeleteEditingClip)
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, 0, "no unnecessary write")
        XCTAssertFalse(model.canUndo)
    }

    func testSaveFailureKeepsBothDraftsAndThePriorProject() async throws {
        let project = try makeProject([1800, 1200])
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.selectEditTool(.framing)
        model.setCropRect(try zoomedCrop(model))
        repository.updateFails = true
        let committed = await model.commitEditing()
        XCTAssertFalse(committed)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(model.project, project)
        XCTAssertTrue(model.editSession?.hasTrimChanges == true)
        XCTAssertTrue(model.editSession?.hasFramingChanges == true)
        XCTAssertEqual(model.editSession?.tool, .framing)
        // Recovery: the next 완료 succeeds with both.
        repository.updateFails = false
        model.editorMessage = nil
        let retried = await model.commitEditing()
        XCTAssertTrue(retried)
        XCTAssertNotNil(model.project.clips[0].framing)
        XCTAssertTrue(model.project.clips[0].trimStart.isSameTime(as: time(300)))
    }

    func testFramingPersistsAcrossRelaunchAndOldClipsKeepTheirAppearance() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("framing-editor-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let project = try makeProject([1800, 1200])
        var committed: ClipFraming?
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
            let (model, _) = try makeEditor(project, repository: swiftData)
            model.beginEditing()
            model.selectEditTool(.framing)
            model.setCropRect(try zoomedCrop(model))
            let done = await model.commitEditing()
            XCTAssertTrue(done)
            committed = model.project.clips[0].framing
        }
        // Keep the container alive: a ModelContext whose container is released traps.
        let reopenedContainer = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let reopened = SwiftDataProjectRepository(modelContext: reopenedContainer.mainContext)
        let loaded = try XCTUnwrap(try reopened.project(id: project.id))
        XCTAssertEqual(loaded.clips[0].framing, committed, "exact round trip")
        XCTAssertNil(loaded.clips[1].framing, "a Clip without framing keeps the default (no migration)")
        XCTAssertNil(loaded.clips[0].editableEnd)
        let model = ProjectEditorModel(project: loaded, repository: reopened, thumbnails: FakeClipThumbnailProvider())
        model.beginEditing()
        XCTAssertEqual(model.editSession?.framing, committed, "re-editing starts from the persisted crop")
    }

    func testWiderPortraitSourceGeometryComesFromTheMedia() async throws {
        let project = try makeProject([1800, 1200])
        let media = ScriptedTrimMedia(presentationSizes: [project.clips[0].id: CGSize(width: 1080, height: 1440)])
        let (model, _) = try makeEditor(project, trimMedia: media)
        model.beginEditing()
        try await waitFor { model.editSession?.framingGeometry != nil }
        XCTAssertEqual(model.editSession?.framingGeometry?.sourceSize, CGSize(width: 1080, height: 1440))
        XCTAssertEqual(model.editSession?.cropRect, CGRect(x: 135, y: 0, width: 810, height: 1440))
        model.selectEditTool(.framing)
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        model.setCropRect(geometry.moved(geometry.defaultRect, by: CGSize(width: -500, height: 0)))
        XCTAssertEqual(model.editSession?.cropRect?.minX, 0, "slid to the leading edge, no empty area")
        XCTAssertEqual(try XCTUnwrap(model.editSession?.framing).normalizedCenterX, 405.0 / 1080.0, accuracy: 1e-9)
    }

    func testUnreadableGeometryDisablesFramingButNotCancelOrDelete() async throws {
        let project = try makeProject([1800, 1200])
        let (model, _) = try makeEditor(project, trimMedia: ScriptedTrimMedia(failing: true))
        model.beginEditing()
        try await waitFor { model.editSession?.framingFailed == true }
        XCTAssertFalse(model.canAdjustFraming)
        model.setCropRect(CGRect(x: 0, y: 0, width: 300, height: 533))
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        XCTAssertTrue(model.canCancelEditing)
        XCTAssertTrue(model.canDeleteEditingClip)
    }

    func testUnavailableClipOffersNoFraming() async throws {
        let project = try makeProject([1800, 1200])
        let missing = project.clips[1].id
        let model = ProjectEditorModel(project: project, repository: FailableProjectRepository(inner: nil), thumbnails: FakeClipThumbnailProvider(),
                                       availability: FakeClipAvailabilityChecker(unavailableClipIDs: [missing]))
        await model.refreshAvailability()
        model.select(missing)
        model.beginEditing()
        XCTAssertFalse(model.canAdjustFraming)
        XCTAssertNil(model.editSession?.framingGeometry)
    }

    func testFramingFrameLoadsForTheSessionAndDropsStaleResults() async throws {
        let project = try makeProject([1800, 1200])
        let (model, _) = try makeEditor(project, trimMedia: ScriptedTrimMedia())
        model.beginEditing()
        try await waitFor { model.editSession?.framingGeometry != nil }
        model.loadFramingFrame(at: .zero, maximumPixelSize: ClipThumbnailPixelSize(width: 108, height: 192))
        try await waitFor { model.framingFrame != nil }
        XCTAssertEqual(model.framingFrame?.width, 108)
        model.cancelEditing()
        XCTAssertNil(model.framingFrame, "released with the session")
    }

    // MARK: Thumbnails

    func testFramingInvalidatesOnlyThatClipsThumbnailAndRequestsTheCrop() async throws {
        let project = try makeProject([1800, 1200])
        let provider = FakeClipThumbnailProvider()
        let (model, _) = try makeEditor(project, thumbnails: provider)
        await model.loadThumbnails(displayScale: 2)
        let identity = model.thumbnailLoadIdentity
        model.beginEditing()
        model.selectEditTool(.framing)
        model.setCropRect(try zoomedCrop(model))
        _ = await model.commitEditing()
        XCTAssertEqual(model.thumbnail(for: project.clips[0].id), .loading, "stale framed thumbnail dropped")
        if case .ready = model.thumbnail(for: project.clips[1].id) {} else { XCTFail("other Clip keeps its thumbnail") }
        XCTAssertNotEqual(model.thumbnailLoadIdentity, identity)
        await model.loadThumbnails(displayScale: 2)
        let requests = await provider.requests
        let last = try XCTUnwrap(requests.last { $0.clipID == project.clips[0].id })
        XCTAssertEqual(last.framing, model.project.clips[0].framing)
        if case .ready = model.thumbnail(for: project.clips[0].id) {} else { XCTFail("reloaded with the crop") }
    }

    func testThumbnailCropMatchesTheFramingAndUnframedThumbnailsAreUnchanged() throws {
        let id = UUID()
        let plain = try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/a.mov"),
                                 sourceDuration: time(600), trimDuration: time(600), sortOrder: 0)
        let image = try XCTUnwrap(SyntheticFramingFrame.image(size: CGSize(width: 1080, height: 1440), maximumPixelSize: ClipThumbnailPixelSize(width: 540, height: 720)))
        let unframed = ClipThumbnailRequest(clip: plain, maximumPixelSize: ClipThumbnailPixelSize(width: 88, height: 156))
        XCTAssertTrue(unframed.cropped(image) === image, "no framing: the same whole frame as before")
        XCTAssertEqual(unframed.decodePixelSize, unframed.maximumPixelSize)

        let framed = try plain.reframed(ClipFraming(normalizedCenterX: 0.25, normalizedCenterY: 0.25, scale: 2))
        let request = ClipThumbnailRequest(clip: framed, maximumPixelSize: ClipThumbnailPixelSize(width: 88, height: 156))
        XCTAssertEqual(request.decodePixelSize, ClipThumbnailPixelSize(width: 176, height: 312))
        let crop = request.cropped(image)
        // 540 × 720 image: fill 405 × 720, scale 2 → 202.5 × 360 around (135, 180) → x 33.75…236.25, y 0…360.
        XCTAssertEqual(crop.width, 204, accuracy: 2)
        XCTAssertEqual(crop.height, 360, accuracy: 2)
        XCTAssertEqual(Double(crop.width) / Double(crop.height), 9.0 / 16.0, accuracy: 0.01)
    }

    private func waitFor(_ condition: @escaping () -> Bool, timeout: TimeInterval = 2) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { return XCTFail("condition not met in time") }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}

// MARK: - Rendered crop

/// The composition really crops what the geometry says, for upright, rotated and mirrored sources, and the thumbnail
/// crop shows the same region (preview / thumbnail consistency).
final class ClipFramingRenderTests: XCTestCase {
    private var scratch: URL!
    private let projectID = UUID()
    /// BGR: top-leading red, top-trailing green, bottom-leading blue, bottom-trailing white.
    private let quadrants: [(UInt8, UInt8, UInt8)] = [(0, 0, 255), (0, 255, 0), (255, 0, 0), (255, 255, 255)]

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("framing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("Media"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: scratch) }

    private func clip(_ name: String, framing: ClipFraming?) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                     sourceDuration: try MediaTime(value: 600, timescale: 600), trimDuration: try MediaTime(value: 600, timescale: 600),
                     framing: framing, sortOrder: 0)
    }

    /// (B, G, R) at unit point `(x, y)` of an image (y down).
    private func colour(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) -> (Int, Int, Int) {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let px = x * CGFloat(image.width), py = (1 - y) * CGFloat(image.height)
        context.draw(image, in: CGRect(x: -px, y: -py, width: CGFloat(image.width), height: CGFloat(image.height)))
        return (Int(pixel[2]), Int(pixel[1]), Int(pixel[0]))
    }

    private func name(_ c: (Int, Int, Int)) -> String {
        let (b, g, r) = (c.0 > 128, c.1 > 128, c.2 > 128)
        switch (b, g, r) {
        case (false, false, true): return "red"
        case (false, true, false): return "green"
        case (true, false, false): return "blue"
        case (true, true, true): return "white"
        default: return "other(\(c))"
        }
    }

    private func samples(_ image: CGImage) -> [String] {
        [(0.08, 0.08), (0.92, 0.08), (0.08, 0.92), (0.92, 0.92), (0.5, 0.5)].map { name(colour(image, $0.0, $0.1)) }
    }

    private func render(_ clip: VlogClip) async throws -> CGImage {
        let built = try await VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch))
            .build(PreviewCompositionRequest(projectID: projectID, orientation: .portrait9x16, clips: [PreviewSourceClip(clip: clip)]))
        let generator = AVAssetImageGenerator(asset: built.asset)
        generator.videoComposition = built.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try await generator.image(at: CMTime(value: 300, timescale: 600)).image
    }

    private func thumbnail(_ clip: VlogClip) async throws -> CGImage {
        try await AVAssetClipThumbnailGenerator().generate(
            from: scratch.appendingPathComponent(clip.mediaRelativePath.value),
            request: ClipThumbnailRequest(clip: clip, maximumPixelSize: ClipThumbnailPixelSize(width: 270, height: 480)))
    }

    func testDefaultAndAdjustedCropsRenderTheExpectedSourceRegion() async throws {
        // 3:4 portrait, upright: quadrants split at x 540, y 720.
        try await PreviewMediaFixture.write(.init(width: 1080, height: 1440, frames: 30, quadrants: quadrants),
                                            to: scratch.appendingPathComponent("Media/q.mov"))
        let centred = try await render(try clip("q", framing: nil))
        XCTAssertEqual(centred.width, 1080); XCTAssertEqual(centred.height, 1920)
        XCTAssertEqual(Array(samples(centred).prefix(4)), ["red", "green", "blue", "white"], "default centred Fill + Crop spans all quadrants")
        // Zoomed 2× into the top-leading quadrant: crop 405 × 720 around (270, 360) lies wholly in red.
        let topLeading = try await render(try clip("q", framing: ClipFraming(normalizedCenterX: 0.25, normalizedCenterY: 0.25, scale: 2)))
        XCTAssertEqual(samples(topLeading), Array(repeating: "red", count: 5))
        // Slid fully trailing at fill scale: crop x 270…1080; the leading samples (x ≈ 335) are still red / blue.
        let trailing = try await render(try clip("q", framing: ClipFraming(normalizedCenterX: 1, normalizedCenterY: 0.5, scale: 1)))
        XCTAssertEqual(Array(samples(trailing).prefix(4)), ["red", "green", "blue", "white"])
        XCTAssertEqual(name(colour(trailing, 0.5, 0.25)), "green", "centre column 675 px is trailing")
    }

    func testRotatedAndMirroredSourcesCropTheSameRegionInPreviewAndThumbnail() async throws {
        let rotate90 = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1440, ty: 0)
        let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1080, ty: 0)
        try await PreviewMediaFixture.write(.init(width: 1440, height: 1080, transform: rotate90, frames: 30, quadrants: quadrants),
                                            to: scratch.appendingPathComponent("Media/r.mov"))
        try await PreviewMediaFixture.write(.init(width: 1080, height: 1440, transform: mirror, frames: 30, quadrants: quadrants),
                                            to: scratch.appendingPathComponent("Media/m.mov"))
        let framings: [ClipFraming?] = [nil, ClipFraming(normalizedCenterX: 0.25, normalizedCenterY: 0.25, scale: 2),
                                        ClipFraming(normalizedCenterX: 0.8, normalizedCenterY: 0.7, scale: 1.6)]
        for name in ["r", "m"] {
            for framing in framings {
                let source = try clip(name, framing: framing)
                let rendered = try await render(source)
                let thumb = try await thumbnail(source)
                if framing != nil {
                    XCTAssertEqual(Double(thumb.width) / Double(thumb.height), 9.0 / 16.0, accuracy: 0.02, "\(name) thumbnail is the 9:16 crop")
                    XCTAssertEqual(samples(rendered), samples(thumb), "\(name) \(String(describing: framing)): preview and thumbnail show the same region")
                }
                // The four output corners show source colour: never black / empty canvas.
                XCTAssertFalse(samples(rendered).prefix(4).contains { $0.hasPrefix("other") }, "\(name): no black / empty output area")
            }
        }
        // Mirroring is the file's own (front camera); it is applied once: the mirrored file's top-leading is green.
        let mirrored = try await render(try clip("m", framing: ClipFraming(normalizedCenterX: 0.25, normalizedCenterY: 0.25, scale: 2)))
        XCTAssertEqual(samples(mirrored), Array(repeating: "green", count: 5))
    }
}
