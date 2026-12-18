import AVFoundation
import XCTest
@testable import Mellow

/// ADR-057 `현재 클립 반복`: playback stays inside the selected Clip, returns to its start at its end and keeps playing.
///
/// The Editor wires the preview's active Clip to the selection (`onActiveClipChange` → `select`) and the selection to
/// the repeat target (`soundLoopClipID` → `setLoopClip`). These tests reproduce that wiring, so a position report at
/// or past the repeated Clip's end that marked the NEXT Clip active would move the repeat target — the device symptom
/// "repeat advances to the next Clip".
@MainActor
final class PreviewClipRepeatTests: XCTestCase {
    private let projectID = UUID()
    private var engine: ScriptedPreviewEngine!
    private var builder: ControlledPreviewBuilder!
    private var controller: EditorPreviewController!
    /// The Editor's selection, following the preview like `ProjectEditorView` does.
    private var selected: UUID?
    private var repeats = true
    private var followed: [UUID] = []

    override func setUp() async throws {
        engine = ScriptedPreviewEngine()
        builder = ControlledPreviewBuilder()
        controller = EditorPreviewController(builder: builder, usage: PreviewMediaUsageRegistry(), engine: engine)
        followed = []
        repeats = true
        controller.onActiveClipChange = { [unowned self] id in
            followed.append(id)
            select(id)
        }
    }

    // MARK: Helpers

    /// `ProjectEditorView`: a new selection moves the preview there and, while repeating, becomes the repeat target.
    private func select(_ id: UUID) {
        selected = id
        if id != controller.activeClipID { controller.selectClip(id) }
        controller.setLoopClip(repeats ? id : nil)
    }

    private func setRepeats(_ value: Bool) {
        repeats = value
        controller.setLoopClip(value ? selected : nil)
    }

    private func clip(_ order: Int, duration600: Int64) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("Media/\(order).mov"),
                     sourceDuration: try MediaTime(value: duration600, timescale: 600), trimDuration: try MediaTime(value: duration600, timescale: 600),
                     sortOrder: order)
    }

    private func t(_ value: Int64) -> CMTime { CMTime(value: value, timescale: 600) }

    private func settle(until condition: @MainActor () async -> Bool = { true }) async {
        for _ in 0..<200 {
            await Task.yield()
            if await condition() { return }
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    private func completeSeeks() { while engine.pendingSeekCount > 0 { engine.completeSeek() } }

    /// Ready with `clips`, `selectedIndex` selected and repeating, playing.
    private func playRepeating(_ clips: [VlogClip], selectedIndex: Int, music: String? = nil, withAudio: Bool = false) async {
        await builder.setWithAudio(withAudio)
        let availability = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, ClipAvailability.available) })
        let id = clips[selectedIndex].id
        selected = id
        controller.update(plan: PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: clips, availability: availability,
                                                 selectedClipID: id, musicTrackID: music),
                          selectedClipID: id)
        await settle { self.controller.phase == .ready }
        completeSeeks()
        controller.selectClip(id)
        completeSeeks()
        controller.setLoopClip(id)
        completeSeeks()
        controller.play()
        completeSeeks()
        followed = []
    }

    private func span(_ clips: [VlogClip], _ index: Int) -> (start: Int64, end: Int64) {
        let start = clips[..<index].reduce(Int64(0)) { $0 + Int64($1.trimDuration.value) }
        return (start, start + Int64(clips[index].trimDuration.value))
    }

    /// The player runs to the repeated Clip's end, with every report a real player can make there: display-refresh
    /// predictions at and past the end, a time report exactly at the end (the forward end time), then the end
    /// notification. Returns the seeks issued.
    private func runToEnd(of clips: [VlogClip], _ index: Int) -> [CMTime] {
        let (start, end) = span(clips, index)
        let before = engine.seeks.count
        for value in stride(from: start + 20, to: end, by: 20) {
            controller.engineWillDisplay(t(value))
            controller.engineDidUpdateTime(t(value))
        }
        controller.engineWillDisplay(t(end))        // the refresh after the last frame
        controller.engineWillDisplay(t(end + 20))   // a prediction one frame beyond it
        controller.engineDidUpdateTime(t(end))      // the player stopped at its forward end time
        controller.engineDidPlayToEnd()
        return Array(engine.seeks[before...])
    }

    private func assertStaysOn(_ clips: [VlogClip], _ index: Int, cycles: Int = 3, file: StaticString = #filePath, line: UInt = #line) {
        let id = clips[index].id
        let (start, end) = span(clips, index)
        for cycle in 1...cycles {
            let seeks = runToEnd(of: clips, index)
            XCTAssertEqual(seeks, [t(start)], "cycle \(cycle): exactly one seek, back to the Clip's start", file: file, line: line)
            XCTAssertEqual(controller.loopClipID, id, "cycle \(cycle): the repeat target is unchanged", file: file, line: line)
            XCTAssertEqual(selected, id, "cycle \(cycle): the selection is unchanged", file: file, line: line)
            XCTAssertEqual(controller.activeClipID, id, file: file, line: line)
            XCTAssertEqual(engine.playbackEnds.last, .some(t(end)), "cycle \(cycle): stops at the Clip's end", file: file, line: line)
            XCTAssertTrue(controller.isPlaying, "cycle \(cycle): no pause", file: file, line: line)
            let plays = engine.playCount
            engine.completeSeek()
            XCTAssertEqual(engine.playCount, plays + 1, "cycle \(cycle): the engine resumes after the seek", file: file, line: line)
        }
        XCTAssertFalse(followed.contains { $0 != id }, "never another Clip highlighted or selected", file: file, line: line)
    }

    // MARK: Staying inside the Clip

    func testFirstMiddleAndLastClipsRepeatWithoutAdvancing() async throws {
        let clips = [try clip(0, duration600: 1200), try clip(1, duration600: 900), try clip(2, duration600: 1500)]
        for index in 0..<3 {
            try await setUp()
            await playRepeating(clips, selectedIndex: index)
            assertStaysOn(clips, index)
        }
    }

    func testShortAndMaximumLengthClipsRepeat() async throws {
        let clips = [try clip(0, duration600: 3000), try clip(1, duration600: 60), try clip(2, duration600: 3000)]
        await playRepeating(clips, selectedIndex: 1)
        assertStaysOn(clips, 1, cycles: 5)
        try await setUp()
        await playRepeating(clips, selectedIndex: 0)
        assertStaysOn(clips, 0)
        try await setUp()
        await playRepeating(clips, selectedIndex: 2)
        assertStaysOn(clips, 2)
    }

    /// A 24 fps Clip on the 1/30 s composition grid: its end falls between grid frames.
    func testAClipEndingBetweenCompositionFramesRepeats() async throws {
        let clips = [try clip(0, duration600: 2260), try clip(1, duration600: 1900), try clip(2, duration600: 600)]
        await playRepeating(clips, selectedIndex: 0)
        assertStaysOn(clips, 0)
        try await setUp()
        await playRepeating(clips, selectedIndex: 1)
        assertStaysOn(clips, 1)
    }

    // MARK: Toggle, navigation and seeking

    func testRepeatOffRestoresSequentialPlaybackAndRapidTogglesSettle() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await playRepeating(clips, selectedIndex: 1)
        for _ in 0..<10 { setRepeats(false); setRepeats(true) }
        completeSeeks()
        XCTAssertEqual(controller.loopClipID, clips[1].id)
        assertStaysOn(clips, 1, cycles: 1)
        setRepeats(false)
        XCTAssertNil(controller.loopClipID)
        XCTAssertEqual(engine.playbackEnds.last, .some(nil), "repeat off: plays on through the Project")
        controller.engineWillDisplay(t(1220))
        controller.engineDidUpdateTime(t(1220))
        XCTAssertEqual(controller.activeClipID, clips[2].id, "sequential playback moves on")
        XCTAssertEqual(selected, clips[2].id, "and the selection follows, as before")
        XCTAssertTrue(controller.isPlaying)
    }

    func testChoosingAnotherClipMovesTheRepeatTarget() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 900), try clip(2, duration600: 600)]
        await playRepeating(clips, selectedIndex: 0)
        select(clips[2].id)   // `다음 클립` or a Thumbnail tap
        XCTAssertEqual(controller.loopClipID, clips[2].id)
        XCTAssertEqual(engine.seeks.last, t(1500))
        XCTAssertEqual(engine.playbackEnds.last, .some(t(2100)))
        completeSeeks()
        assertStaysOn(clips, 2)
        select(clips[0].id)   // back to an earlier Clip
        completeSeeks()
        XCTAssertEqual(engine.playbackEnds.last, .some(t(600)))
        assertStaysOn(clips, 0)
    }

    func testSeekingNearTheClipEndStaysInsideTheClip() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await playRepeating(clips, selectedIndex: 1)
        controller.beginScrub()
        controller.scrub(toSeconds: 1.99)
        controller.endScrub()
        completeSeeks()
        XCTAssertEqual(controller.loopClipID, clips[1].id, "a position inside the repeated Clip keeps it")
        assertStaysOn(clips, 1, cycles: 2)
        controller.beginScrub()
        controller.scrub(toSeconds: 1.0)
        controller.endScrub()
        completeSeeks()
        XCTAssertEqual(controller.loopClipID, clips[1].id, "its very start too")
        assertStaysOn(clips, 1, cycles: 1)
    }

    // MARK: Sound levels and music

    func testVolumeChangesDuringRepeatNeitherMoveTheTargetNorSeek() async throws {
        for (withAudio, music) in [(true, "first-train" as String?), (true, nil), (false, nil)] {
            try await setUp()
            let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
            await playRepeating(clips, selectedIndex: 1, music: music, withAudio: withAudio)
            let seeks = engine.seeks.count
            for volume in stride(from: 100, through: 0, by: -10) {
                controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[1].id: volume], musicVolume: 100 - volume))
                controller.engineWillDisplay(t(900))
            }
            controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[1].id: 50], musicVolume: 0))   // music muted
            XCTAssertEqual(engine.seeks.count, seeks, "no seek")
            XCTAssertEqual(controller.loopClipID, clips[1].id)
            XCTAssertEqual(controller.audioLevels.clipVolumes[clips[1].id], 50, "levels address the repeated Clip")
            assertStaysOn(clips, 1, cycles: 2)
        }
    }
}
