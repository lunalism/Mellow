import AVFoundation
import XCTest
@testable import Mellow

/// Phase 7 Trim preview: one Clip over its editable range (item time = Clip media time), playback bounded to the
/// draft selection, handle drags seek without rebuilding, stale builds / seeks dropped, media released on close.
@MainActor
final class TrimPreviewControllerTests: XCTestCase {
    private var engine: ScriptedPreviewEngine!
    private var builder: ControlledPreviewBuilder!
    private var usage: PreviewMediaUsageRegistry!
    private var controller: TrimPreviewController!
    private let projectID = UUID()

    override func setUp() async throws {
        engine = ScriptedPreviewEngine()
        builder = ControlledPreviewBuilder()
        usage = PreviewMediaUsageRegistry()
        controller = TrimPreviewController(builder: builder, usage: usage, engine: engine)
    }

    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }
    private func cm(_ value: Int64) -> CMTime { CMTime(value: value, timescale: 600) }

    private func clip(_ name: String = "c", source: Int64 = 1920, accepted: Int64 = 1900) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                     sourceDuration: time(source), trimDuration: time(accepted), sortOrder: 0)
    }

    private func draft(_ start: Int64, _ end: Int64) -> ClipTrimSelection { ClipTrimSelection(start: time(start), end: time(end)) }

    private func loadReady(_ clip: VlogClip, end: Int64 = 1900, draft: ClipTrimSelection? = nil) async throws {
        controller.load(clip: clip, orientation: .portrait9x16, editableEnd: time(end), draft: draft ?? self.draft(0, end))
        try await waitFor { self.controller.phase == .ready }
        engine.completeSeek()
    }

    func testLoadsTheWholeEditableRangeNeverThePadding() async throws {
        try await loadReady(try clip(), draft: draft(300, 1500))
        let request = try XCTUnwrap(controller.request)
        XCTAssertEqual(request.clips.count, 1)
        XCTAssertEqual(request.clips[0].trimStart, .zero)
        XCTAssertEqual(request.clips[0].trimDuration, time(1900), "editable end, not the 1920/600 working-file duration")
        XCTAssertEqual(engine.seeks.first, cm(300), "shows the draft start")
        XCTAssertEqual(engine.playbackEnds.last ?? nil, cm(1500), "playback stops at the draft end")
    }

    func testHandleDragPausesAndShowsTheEdgeWithoutRebuilding() async throws {
        try await loadReady(try clip())
        controller.play()
        XCTAssertTrue(controller.isPlaying)
        let loads = engine.loaded.count
        controller.updateSelection(draft(300, 1900), showing: .start)
        XCTAssertFalse(controller.isPlaying, "a handle drag stops playback")
        XCTAssertEqual(engine.seeks.last, cm(300))
        controller.updateSelection(draft(300, 1200), showing: .end)
        engine.completeSeek()
        XCTAssertEqual(engine.seeks.last, CMTimeSubtract(cm(1200), TrimPreviewController.halfFrame), "the last frame before the end")
        XCTAssertEqual(engine.playbackEnds.last ?? nil, cm(1200))
        XCTAssertEqual(engine.loaded.count, loads, "no rebuild per drag")
    }

    func testRapidDragsChaseOnlyTheLatestSeek() async throws {
        try await loadReady(try clip())
        for start in stride(from: Int64(20), through: 600, by: 20) {
            controller.updateSelection(draft(start, 1900), showing: .start)
        }
        XCTAssertEqual(engine.pendingSeekCount, 1, "one seek in flight")
        engine.completeSeek()
        XCTAssertEqual(engine.seeks.last, cm(600), "then exactly the latest")
        engine.completeSeek()
        XCTAssertEqual(engine.pendingSeekCount, 0)
    }

    func testPlayFromTheEndRestartsAtTheSelectionStart() async throws {
        try await loadReady(try clip(), draft: draft(300, 1200))
        controller.play()
        engine.completeSeek()
        controller.engineDidPlayToEnd()
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(controller.currentTime, cm(1200))
        controller.play()
        XCTAssertEqual(engine.seeks.last, cm(300), "selection start")
        XCTAssertTrue(controller.isPlaying)
    }

    func testScrubStaysInsideTheSelection() async throws {
        try await loadReady(try clip(), draft: draft(300, 1200))
        controller.beginScrub()
        controller.scrub(toSeconds: 0.1)
        XCTAssertEqual(controller.currentTime, cm(300))
        controller.scrub(toSeconds: 3)
        XCTAssertEqual(controller.currentTime, cm(1200))
        controller.endScrub()
        XCTAssertFalse(controller.isScrubbing)
    }

    func testStaleBuildIsDroppedAndItsMediaReleased() async throws {
        await builder.setAutoResolve(false)
        let first = try clip("a"), second = try clip("b")
        controller.load(clip: first, orientation: .portrait9x16, editableEnd: time(1900), draft: draft(0, 1900))
        try await waitFor { await self.builder.waitingCount == 1 }
        controller.load(clip: second, orientation: .portrait9x16, editableEnd: time(1900), draft: draft(0, 1900))
        try await waitFor { await self.builder.waitingCount == 2 }
        await builder.resolve(at: 0)
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(engine.loaded.isEmpty, "the first Clip's late build never loads")
        await builder.resolve(at: 0)
        try await waitFor { self.controller.phase == .ready }
        XCTAssertEqual(engine.loaded.last?.clips.first?.clipID, second.id)
        let inUse = await usage.isInUse(first.mediaRelativePath)
        XCTAssertFalse(inUse, "released")
    }

    func testSuspendReleasesTheItemAndTheMedia() async throws {
        let c = try clip()
        try await loadReady(c)
        let inUse = await usage.isInUse(c.mediaRelativePath)
        XCTAssertTrue(inUse)
        controller.suspend()
        XCTAssertEqual(controller.phase, .idle)
        XCTAssertFalse(engine.isLoaded)
        try await waitFor { await !self.usage.isInUse(c.mediaRelativePath) }
    }

    func testLeavingTheForegroundPauses() async throws {
        try await loadReady(try clip())
        controller.play()
        controller.appDidLeaveForeground()
        XCTAssertFalse(controller.isPlaying)
    }

    // MARK: Real AVPlayer: only the selected range plays, audio included

    func testRealPlayerPlaysOnlyTheSelectedRangeWithAudio() async throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("trim-\(UUID().uuidString)", isDirectory: true)
        let media = scratch.appendingPathComponent("Media", isDirectory: true)
        try FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        try await PreviewMediaFixture.write(.init(frameDuration600: 25, frames: 48, bgr: (0, 255, 0), audio: true),
                                            to: media.appendingPathComponent("r.mov"))
        let clip = try clip("r", source: 1200, accepted: 1200)
        let real = AVPreviewPlaybackEngine()
        real.avPlayer.isMuted = true
        let controller = TrimPreviewController(builder: VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch)),
                                               usage: PreviewMediaUsageRegistry(), engine: real)
        controller.load(clip: clip, orientation: .portrait9x16, editableEnd: time(1200), draft: draft(300, 600))
        try await waitFor(timeout: 10) { controller.phase == .ready }
        let item = try XCTUnwrap(real.avPlayer.currentItem)
        try await waitFor(timeout: 10) { item.status == .readyToPlay }
        XCTAssertEqual(item.forwardPlaybackEndTime, cm(600), "bounded at the draft end")
        let audioTracks = try await item.asset.loadTracks(withMediaType: .audio)
        XCTAssertFalse(audioTracks.isEmpty, "the Clip's audio is part of the range composition")
        controller.play()
        try await waitFor(timeout: 10) { !controller.isPlaying && controller.currentTime == self.cm(600) }
        XCTAssertLessThanOrEqual(real.avPlayer.currentTime().seconds, 1.0 + 1.0 / 30, "stopped at the end handle, not the Clip end")
        XCTAssertGreaterThanOrEqual(real.avPlayer.currentTime().seconds, 0.5)
        controller.suspend()
        XCTAssertNil(real.avPlayer.currentItem)
    }

    private func waitFor(timeout: TimeInterval = 2, _ condition: @escaping () async -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !(await condition()) {
            guard Date() < deadline else { return XCTFail("condition not met in time") }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
