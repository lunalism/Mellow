import AVFoundation
import XCTest
@testable import Mellow

/// Scripted engine: records calls, holds seek completions until the test releases them.
@MainActor
final class ScriptedPreviewEngine: PreviewPlaybackEngine {
    weak var delegate: PreviewPlaybackEngineDelegate?
    var player: AVPlayer? { nil }
    private(set) var loaded: [PreviewCompositionRequest] = []
    private(set) var unloadCount = 0
    private(set) var playCount = 0
    private(set) var pauseCount = 0
    private(set) var seeks: [CMTime] = []
    private var pendingSeeks: [(Bool) -> Void] = []
    var isLoaded = false
    private(set) var playbackEnds: [CMTime?] = []
    func setPlaybackEnd(_ time: CMTime?) { playbackEnds.append(time) }
    /// ADR-057: every audio mix handed over (nil = the unprocessed Clip audio).
    private(set) var audioMixes: [AVAudioMix?] = []
    func setAudioMix(_ mix: AVAudioMix?) { audioMixes.append(mix) }

    func load(_ composition: BuiltPreviewComposition) { loaded.append(composition.request); isLoaded = true }
    func unload() { unloadCount += 1; isLoaded = false }
    func play() { playCount += 1 }
    func pause() { pauseCount += 1 }
    /// What the player reports as its current time (tests set it to the frame "on screen").
    var currentTime: CMTime = .invalid
    func seek(to time: CMTime, completion: @escaping @MainActor (Bool) -> Void) {
        seeks.append(time)
        pendingSeeks.append(completion)
    }
    /// ADR-058 range step: the tolerance of each seek issued through the tolerant API (exact = zero / zero).
    private(set) var tolerances: [(before: CMTime, after: CMTime)] = []
    func seek(to time: CMTime, toleranceBefore before: CMTime, toleranceAfter after: CMTime, completion: @escaping @MainActor (Bool) -> Void) {
        tolerances.append((before, after))
        seek(to: time, completion: completion)
    }
    private(set) var loadedSources: [URL] = []
    func loadSource(_ url: URL) { loadedSources.append(url); isLoaded = true }

    var pendingSeekCount: Int { pendingSeeks.count }

    /// Completes the oldest pending seek.
    func completeSeek(finished: Bool = true) {
        guard !pendingSeeks.isEmpty else { return }
        pendingSeeks.removeFirst()(finished)
    }
    /// Completes the most recently issued pending seek (an earlier one stays pending, like a cancelled seek whose
    /// completion arrives late).
    func completeLatestSeek(finished: Bool = true) {
        guard !pendingSeeks.isEmpty else { return }
        pendingSeeks.removeLast()(finished)
    }
}

/// Builder whose results the test resolves explicitly (or immediately when `autoResolve`).
actor ControlledPreviewBuilder: PreviewCompositionBuilding {
    private var waiting: [(PreviewCompositionRequest, CheckedContinuation<BuiltPreviewComposition, Error>)] = []
    private(set) var requests: [PreviewCompositionRequest] = []
    private var failure: PreviewCompositionError?
    private var autoResolve: Bool
    /// Builds carry an original-sound track layout (ADR-057 live taps), not only video.
    private var withAudio = false

    init(autoResolve: Bool = true) { self.autoResolve = autoResolve }

    func setWithAudio(_ value: Bool) { withAudio = value }

    func setAutoResolve(_ value: Bool) { autoResolve = value }
    func setFailure(_ error: PreviewCompositionError?) { failure = error }
    var waitingCount: Int { waiting.count }

    func build(_ request: PreviewCompositionRequest) async throws -> BuiltPreviewComposition {
        requests.append(request)
        if let failure { throw failure }
        if autoResolve { return Self.make(request, withAudio: withAudio) }
        return try await withCheckedThrowingContinuation { waiting.append((request, $0)) }
    }

    /// Resolves the waiting build at `index` (in arrival order).
    func resolve(at index: Int) {
        let (request, continuation) = waiting.remove(at: index)
        continuation.resume(returning: Self.make(request, withAudio: withAudio))
    }

    static func make(_ request: PreviewCompositionRequest, withAudio: Bool = false) -> BuiltPreviewComposition {
        let video = AVMutableVideoComposition()
        video.frameDuration = VideoCompositionBuilder.frameDuration
        let timeline = PreviewTimeline(clips: request.clips)
        var built = BuiltPreviewComposition(asset: AVMutableComposition(), videoComposition: video, request: request, timeline: timeline)
        if withAudio {
            let segments = timeline.segments.map {
                ProjectAudioMixPlan.Segment(clipID: $0.clipID, start: $0.start.seconds, duration: $0.duration.seconds, peak: 0.5)
            }
            built.audio = PreviewAudioLayout(clipTrackID: 2, musicTrackIDs: [], segments: segments, clipsWithoutAudio: [],
                                             musicTrackID: nil, musicTimeline: nil, musicPeak: 0, isMusicUnavailable: false)
        }
        return built
    }
}

@MainActor
final class EditorPreviewControllerTests: XCTestCase {
    private let projectID = UUID()
    private var engine: ScriptedPreviewEngine!
    private var builder: ControlledPreviewBuilder!
    private var usage: PreviewMediaUsageRegistry!
    private var controller: EditorPreviewController!
    private var followed: [UUID] = []

    override func setUp() async throws {
        engine = ScriptedPreviewEngine()
        builder = ControlledPreviewBuilder()
        usage = PreviewMediaUsageRegistry()
        controller = EditorPreviewController(builder: builder, usage: usage, engine: engine)
        followed = []
        controller.onActiveClipChange = { [unowned self] in self.followed.append($0) }
    }

    // MARK: Helpers

    private func clip(_ order: Int, duration600: Int64) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("Media/\(order).mov"),
                     sourceDuration: try MediaTime(value: duration600, timescale: 600), trimDuration: try MediaTime(value: duration600, timescale: 600),
                     sortOrder: order)
    }

    private func plan(_ clips: [VlogClip], unavailable: Set<UUID> = [], selected: UUID?) -> PreviewPlan {
        var availability: [UUID: ClipAvailability] = [:]
        for clip in clips { availability[clip.id] = unavailable.contains(clip.id) ? .unavailable(.mediaMissing) : .available }
        return PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: clips, availability: availability, selectedClipID: selected)
    }

    private func t(_ value: Int64) -> CMTime { CMTime(value: value, timescale: 600) }

    /// Lets the build task and actor hops run.
    private func settle(until condition: @MainActor () async -> Bool = { true }) async {
        for _ in 0..<200 {
            await Task.yield()
            if await condition() { return }
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    private func readyController(_ clips: [VlogClip], selected: UUID? = nil) async {
        controller.update(plan: plan(clips, selected: selected ?? clips.first?.id), selectedClipID: selected ?? clips.first?.id)
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(controller.phase, .ready)
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
    }

    // MARK: Build lifecycle and stale results

    func testBuildsTheCurrentPlanAndRegistersItsMediaUntilSuspended() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 900)]
        controller.update(plan: plan(clips, selected: clips[0].id), selectedClipID: clips[0].id)
        XCTAssertEqual(controller.phase, .preparing)
        XCTAssertEqual(controller.duration, t(1500), "duration is known before the build finishes")
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(engine.loaded.count, 1)
        let inUse = await usage.isInUse(try RelativeMediaPath("Media/1.mov"))
        XCTAssertTrue(inUse)
        controller.suspend()
        await settle { await self.usage.activeTokenCount == 0 }
        let tokens = await usage.activeTokenCount
        XCTAssertEqual(tokens, 0, "suspending releases every media usage")
        XCTAssertFalse(engine.isLoaded)
        XCTAssertEqual(controller.phase, .idle)
    }

    func testALateBuildResultOfAnOlderStateIsNeverApplied() async throws {
        await builder.setAutoResolve(false)
        let a = try clip(0, duration600: 600), b = try clip(1, duration600: 600)
        controller.update(plan: plan([a, b], selected: a.id), selectedClipID: a.id)
        await settle { await self.builder.waitingCount == 1 }
        // Reorder before the first build finishes.
        controller.update(plan: plan([b, a], selected: a.id), selectedClipID: a.id)
        await settle { await self.builder.waitingCount == 2 }
        await builder.resolve(at: 1)   // the current state finishes first …
        await settle { self.controller.phase == .ready }
        await builder.resolve(at: 0)   // … the stale one arrives late
        await settle { await self.usage.activeTokenCount == 1 }
        XCTAssertEqual(engine.loaded.map { $0.clips.map(\.clipID) }, [[b.id, a.id]], "only the current state is loaded")
        let tokens = await usage.activeTokenCount
        XCTAssertEqual(tokens, 1, "the stale build released its usage")
    }

    func testIdenticalPlanDoesNotRebuild() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.update(plan: plan(clips, selected: clips[1].id), selectedClipID: clips[1].id)
        await settle()
        let requests = await builder.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(engine.loaded.count, 1)
    }

    func testFailedBuildIsReportedAndPlayRetries() async throws {
        await builder.setFailure(.mediaMissing(clipID: UUID()))
        let clips = [try clip(0, duration600: 600)]
        controller.update(plan: plan(clips, selected: clips[0].id), selectedClipID: clips[0].id)
        await settle { self.controller.phase == .failed }
        XCTAssertEqual(controller.phase, .failed)
        XCTAssertTrue(controller.canTogglePlayback, "Play is the retry")
        await settle { await self.usage.activeTokenCount == 0 }
        await builder.setFailure(nil)
        controller.play()
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(controller.phase, .ready)
        XCTAssertEqual(engine.playCount, 1, "the retry plays once ready")
        XCTAssertTrue(controller.isPlaying)
    }

    func testPlaybackFailureUnloadsAndReleases() async throws {
        let clips = [try clip(0, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.engineDidFail()
        XCTAssertEqual(controller.phase, .failed)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(engine.isLoaded)
        await settle { await self.usage.activeTokenCount == 0 }
        let tokens = await usage.activeTokenCount
        XCTAssertEqual(tokens, 0)
    }

    // MARK: Play / pause

    func testRepeatedPlayPauseEndsInTheLastRequestedState() async throws {
        await readyController([try clip(0, duration600: 600)])
        let pauses = engine.pauseCount
        for _ in 0..<101 { controller.togglePlayback() }
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(engine.playCount, 51)
        controller.togglePlayback()
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(engine.pauseCount - pauses, 51, "one engine command per change of intent")
        controller.engineDidStopPlayback()
        XCTAssertFalse(controller.isPlaying)
    }

    func testPlayAtTheEndStartsOverFromTheFirstClip() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.engineDidPlayToEnd()
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(controller.currentTime, t(1200))
        XCTAssertEqual(controller.activeClipID, clips[1].id)
        let plays = engine.playCount
        controller.play()
        XCTAssertEqual(engine.seeks.last, .zero)
        XCTAssertEqual(controller.activeClipID, clips[0].id)
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(engine.playCount, plays, "the engine waits for the restart seek")
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, plays + 1, "then starts once, from the first frame")
    }

    func testPlayPressedWhilePreparingStartsOnceReady() async throws {
        await builder.setAutoResolve(false)
        let clips = [try clip(0, duration600: 600)]
        controller.update(plan: plan(clips, selected: clips[0].id), selectedClipID: clips[0].id)
        controller.play()
        XCTAssertEqual(engine.playCount, 0)
        await settle { await self.builder.waitingCount == 1 }
        await builder.resolve(at: 0)
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(engine.playCount, 1)
    }

    func testEditingHoldPausesAndDisablesTransport() async throws {
        await readyController([try clip(0, duration600: 600)])
        controller.play()
        controller.setHeldByEditing(true)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.canTogglePlayback)
        XCTAssertFalse(controller.canScrub)
        controller.play()
        XCTAssertEqual(engine.playCount, 1, "no play while held")
        XCTAssertFalse(controller.isPlaying)
        controller.setHeldByEditing(false)
        XCTAssertTrue(controller.canTogglePlayback)
        XCTAssertFalse(controller.isPlaying, "release never resumes by itself")
    }

    func testLeavingTheForegroundAndInterruptionsPauseWithoutResuming() async throws {
        await readyController([try clip(0, duration600: 600)])
        controller.play()
        controller.appDidLeaveForeground()
        XCTAssertFalse(controller.isPlaying)
        controller.play()
        controller.engineDidStopPlayback()   // e.g. an audio interruption paused the player
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.isEngineRunning)
        controller.play()
        XCTAssertTrue(controller.isEngineRunning, "only an explicit Play starts it again")
    }

    // MARK: Seeking, scrubbing, boundaries

    func testRapidScrubbingIssuesOnlyTheLatestPositionAfterEachSeek() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await readyController(clips)
        let before = engine.seeks.count
        controller.beginScrub()
        for step in 1...50 { controller.scrub(toSeconds: Double(step) * 0.03) }
        XCTAssertEqual(engine.seeks.count - before, 1, "one seek in flight at a time")
        engine.completeSeek()
        XCTAssertEqual(engine.seeks.count - before, 2)
        XCTAssertEqual(engine.seeks.last!.seconds, 1.5, accuracy: 0.002, "the chase goes straight to the latest position")
        controller.endScrub()
        engine.completeSeek()
        XCTAssertEqual(engine.pendingSeekCount, 0, "the release position equals the last chased one")
        XCTAssertEqual(controller.activeClipID, clips[1].id, "1.5 s lies in the second 1 s Clip")
        XCTAssertEqual(followed.last, clips[1].id, "the selection followed the scrub")
    }

    /// Option A (2026-12-16): the Editor centres the timeline without animation exactly when a Clip change comes
    /// from a live drag (finger down); a discrete VoiceOver step keeps the animated follow; the release is not live.
    func testLiveScrubClipChangesAreReportedAsLiveAndDiscreteStepsAreNot() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await readyController(clips)
        var reports: [(UUID, Bool)] = []
        controller.onActiveClipChange = { [unowned self] id in reports.append((id, self.controller.isLiveScrubbing)) }
        XCTAssertFalse(controller.isLiveScrubbing)
        controller.beginScrub()
        XCTAssertTrue(controller.isLiveScrubbing)
        for seconds in [2.5, 0.2, 2.9, 1.4] { controller.scrub(toSeconds: seconds) }
        XCTAssertEqual(reports.map(\.0), [clips[2].id, clips[0].id, clips[2].id, clips[1].id], "every Clip change, both directions")
        XCTAssertTrue(reports.allSatisfy(\.1), "changes during the drag are live")
        controller.endScrub()
        XCTAssertFalse(controller.isLiveScrubbing, "the release is not a live change")
        engine.completeSeek()

        reports = []
        controller.scrubOrStep(toSeconds: 2.2)
        XCTAssertEqual(reports.map(\.0), [clips[2].id])
        XCTAssertEqual(reports.map(\.1), [false], "a discrete step keeps the animated follow")
        XCTAssertFalse(controller.isScrubbing)
        XCTAssertFalse(controller.isLiveScrubbing)
    }

    func testScrubClampsToTheTimelineAndResumesOnlyIfItWasPlaying() async throws {
        await readyController([try clip(0, duration600: 600)])
        controller.beginScrub()
        controller.scrub(toSeconds: 99)
        XCTAssertEqual(controller.currentSeconds, 1, accuracy: 0.001)
        controller.scrub(toSeconds: -4)
        XCTAssertEqual(controller.currentSeconds, 0)
        controller.scrub(toSeconds: .nan)
        XCTAssertEqual(controller.currentSeconds, 0)
        controller.endScrub()
        XCTAssertFalse(controller.isPlaying)
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        controller.play()
        controller.beginScrub()
        XCTAssertTrue(controller.isPlaying, "the intent (and the button) stays while dragging")
        XCTAssertFalse(controller.isEngineRunning, "the engine holds while dragging")
        controller.scrub(toSeconds: 0.5)
        controller.endScrub()
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertTrue(controller.isPlaying)
        XCTAssertTrue(controller.isEngineRunning, "resumes after the drag")
    }

    // MARK: Scrub release and resume (owner iPhone 12 report: play → pause → play when scrubbing to zero)

    /// Scrubs a playing or paused preview through `positions`, then checks the release seek and the resume.
    private func scrubAndRelease(through positions: [Double], wasPlaying: Bool, file: StaticString = #filePath, line: UInt = #line) {
        if wasPlaying { controller.play() }
        let plays = engine.playCount
        controller.beginScrub()
        for position in positions {
            controller.scrub(toSeconds: position)
            XCTAssertEqual(controller.isPlaying, wasPlaying, "no transient button state while dragging", file: file, line: line)
        }
        controller.endScrub()
        XCTAssertEqual(controller.isPlaying, wasPlaying, file: file, line: line)
        XCTAssertEqual(engine.playCount, plays, "nothing plays before the final seek settles", file: file, line: line)
        while engine.pendingSeekCount > 0 {
            XCTAssertFalse(controller.isEngineRunning, "no audio from the old position while a seek is pending", file: file, line: line)
            engine.completeSeek()
        }
        XCTAssertEqual(engine.playCount, plays + (wasPlaying ? 1 : 0), "resumes exactly once, only if it was playing", file: file, line: line)
        XCTAssertEqual(controller.isEngineRunning, wasPlaying, file: file, line: line)
        XCTAssertEqual(controller.isPlaying, wasPlaying, file: file, line: line)
    }

    func testScrubbingAPlayingPreviewToExactlyZeroShowsTheFirstFrameAndResumesOnce() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.engineDidUpdateTime(t(900))
        scrubAndRelease(through: [1.2, 0.6, 0.2, 0, -3, 0], wasPlaying: true)
        XCTAssertEqual(CMTimeCompare(engine.seeks.last!, .zero), 0, "the release seek is exactly zero, not slightly above it")
        XCTAssertEqual(controller.currentTime, .zero)
        XCTAssertEqual(controller.activeClipID, clips[0].id)
        XCTAssertEqual(controller.currentSeconds, 0)
    }

    func testScrubbingAPausedPreviewToZeroStaysPaused() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        controller.engineDidUpdateTime(t(900))
        scrubAndRelease(through: [0.8, 0], wasPlaying: false)
        XCTAssertEqual(CMTimeCompare(engine.seeks.last!, .zero), 0)
        XCTAssertEqual(engine.playCount, 0)
    }

    func testScrubbingToNearZeroSeeksToThatPosition() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        controller.play()
        controller.engineDidUpdateTime(t(900))
        scrubAndRelease(through: [0.5, 1.0 / 30], wasPlaying: true)
        XCTAssertEqual(engine.seeks.last, t(20), "near zero is not snapped to zero")
        scrubAndRelease(through: [0.0004], wasPlaying: true)
        XCTAssertEqual(CMTimeCompare(engine.seeks.last!, .zero), 0, "below the 1/600 s grid rounds to the exact start")
    }

    func testRapidRepeatedScrubsResumeOnceAfterTheLastSeekAndIgnoreStaleCompletions() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await readyController(clips)
        controller.play()
        let plays = engine.playCount
        for round in 0..<6 {
            controller.beginScrub()
            // The previous release's seek completes only after this drag began: it may not resume playback.
            if round.isMultiple(of: 2) { engine.completeSeek() }
            XCTAssertEqual(engine.playCount, plays)
            controller.scrub(toSeconds: 2.5 - Double(round) * 0.5)
            controller.endScrub()
            XCTAssertTrue(controller.isPlaying)
        }
        controller.beginScrub()
        controller.scrub(toSeconds: 0)
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertEqual(engine.playCount, plays, "still dragging: nothing resumes")
        controller.endScrub()
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertEqual(engine.playCount, plays + 1, "one resume, after the final seek")
        XCTAssertEqual(CMTimeCompare(engine.seeks.last!, .zero), 0)
        engine.completeSeek()   // a completion with nothing pending changes nothing
        XCTAssertEqual(engine.playCount, plays + 1)
    }

    func testPauseDuringTheReleaseSeekKeepsThePreviewPaused() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        controller.play()
        controller.beginScrub()
        controller.scrub(toSeconds: 0)
        controller.endScrub()
        controller.togglePlayback()   // the latest explicit intent: pause
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.isEngineRunning, "a settled seek never overrides a later Pause")
    }

    func testAnInterruptionWhileTheReleaseSeekSettlesIsNotUndone() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        controller.play()
        controller.beginScrub()
        controller.scrub(toSeconds: 0)
        controller.endScrub()
        controller.engineDidStopPlayback()
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.isEngineRunning)
    }

    func testScrubbingAfterPlaybackCompletedStaysPausedAndPlaysFromThere() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.engineDidPlayToEnd()
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.isEngineRunning)
        scrubAndRelease(through: [1.5, 0], wasPlaying: false)
        XCTAssertEqual(CMTimeCompare(engine.seeks.last!, .zero), 0)
        let seeks = engine.seeks.count, plays = engine.playCount
        controller.play()
        XCTAssertEqual(engine.seeks.count, seeks, "not at the end any more: no restart seek")
        XCTAssertEqual(engine.playCount, plays + 1, "plays at once from the first frame")
        // And a completed playback scrubbed while playing again resumes once.
        controller.engineDidPlayToEnd()
        controller.play()
        engine.completeSeek()
        scrubAndRelease(through: [0.7, 0], wasPlaying: true)
    }

    func testSliderEchoOfTheShownPositionIsNoNewSeek() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        controller.play()
        scrubAndRelease(through: [0], wasPlaying: true)
        let seeks = engine.seeks.count, plays = engine.playCount, pauses = engine.pauseCount
        controller.scrubOrStep(toSeconds: 0)   // the slider repeats its last value after release
        XCTAssertEqual(engine.seeks.count, seeks)
        XCTAssertEqual(engine.playCount, plays)
        XCTAssertEqual(engine.pauseCount, pauses, "no pause / play cycle from an echo")
    }

    func testDiscreteStepSeeksOnce() async throws {
        await readyController([try clip(0, duration600: 600), try clip(1, duration600: 600)])
        let before = engine.seeks.count
        controller.scrubOrStep(toSeconds: 1.2)
        XCTAssertEqual(engine.seeks.count - before, 1)
        engine.completeSeek()
        XCTAssertEqual(engine.pendingSeekCount, 0)
        XCTAssertFalse(controller.isScrubbing)
    }

    func testSelectionFollowsPlaybackAcrossClipBoundariesOncePerChange() async throws {
        // Device fixture boundary: 30 fps Clip (2260/600 s) → 24 fps Clip (1900/600 s).
        let a = try clip(0, duration600: 2260), b = try clip(1, duration600: 1900)
        await readyController([a, b])
        controller.play()
        for value in stride(from: Int64(2100), through: 2400, by: 30) { controller.engineDidUpdateTime(t(value)) }
        XCTAssertEqual(followed, [b.id], "exactly one change at the boundary")
        XCTAssertEqual(controller.activeClipID, b.id)
        controller.engineDidUpdateTime(t(9999))
        XCTAssertEqual(controller.currentTime, t(4160), "position is clamped to the timeline")
    }

    /// The device validation project's nine Clips (durations in 1/600 s; Clip 9 is 24 fps). On the 1/30 s composition grid
    /// (frame n at 20·n / 600 s) the first frame of each Clip is the first grid frame at or after its start;
    /// most starts there fall between grid frames (5 → 6 at 11118, 8 → 9 at 17577).
    private let deviceDurations: [Int64] = [2260, 2399, 1800, 2399, 2260, 1800, 2399, 2260, 1900]

    func testEveryDeviceBoundarySwitchesOnTheFrameThatShowsTheNewClip() async throws {
        let clips = try deviceDurations.enumerated().map { try clip($0.offset, duration600: $0.element) }
        await readyController(clips)
        controller.play()
        var start: Int64 = 0
        for index in 1..<clips.count {
            start += deviceDurations[index - 1]
            let firstFrame = (start + 19) / 20 * 20   // first grid frame at or after the Clip start
            // The refresh that will show the last frame of the previous Clip keeps it highlighted, even when
            // its item time already lies past the Clip start (an off-grid start shows the old frame there).
            controller.engineWillDisplay(t(firstFrame - 1))
            XCTAssertEqual(controller.activeClipID, clips[index - 1].id, "Clip \(index) until its last frame (start \(start))")
            if start < firstFrame {
                controller.engineWillDisplay(t(start))
                XCTAssertEqual(controller.activeClipID, clips[index - 1].id, "Clip \(index + 1)'s start is between frames: not yet")
            }
            // The refresh that shows frame `firstFrame` switches, in that same refresh.
            controller.engineWillDisplay(t(firstFrame))
            XCTAssertEqual(controller.activeClipID, clips[index].id, "Clip \(index + 1) with its first frame (\(firstFrame))")
            // A later periodic reading of the current (earlier) time never steps back.
            controller.engineDidUpdateTime(t(firstFrame - 15))
            XCTAssertEqual(controller.activeClipID, clips[index].id)
        }
        XCTAssertEqual(followed, Array(clips.dropFirst().map(\.id)), "exactly one change per boundary, in order")
        XCTAssertEqual(engine.seeks.count, 0, "following never seeks")
    }

    /// The selection is prepared one UI update before the refresh that shows the new Clip. Stopped inside that
    /// window the player keeps showing the previous Clip, so the selection (which Delete acts on) returns to it.
    func testPauseInsideThePreparedWindowSettlesOnTheClipOnScreen() async throws {
        let clips = try deviceDurations.enumerated().map { try clip($0.offset, duration600: $0.element) }
        await readyController(clips)
        controller.onActiveClipChange = { [unowned self] id in self.followed.append(id); self.controller.selectClip(id) }
        controller.play()
        // 5 → 6 (start 11118, first frame 11120) and 8 → 9 (30 → 24 fps; start 17577, first frame 17580).
        for (index, firstFrame) in [(5, Int64(11120)), (8, Int64(17580))] {
            controller.engineWillDisplay(t(firstFrame))
            XCTAssertEqual(controller.activeClipID, clips[index].id, "prepared for the refresh that shows Clip \(index + 1)")
            engine.currentTime = t(firstFrame - 3)   // stopped before that refresh: the previous Clip's last frame
            let seeks = engine.seeks.count
            controller.pause()
            XCTAssertEqual(controller.activeClipID, clips[index - 1].id, "Clip \(index) is on screen, so it stays selected")
            XCTAssertEqual(followed.last, clips[index - 1].id, "the Editor selection follows back")
            XCTAssertEqual(engine.seeks.count, seeks, "settling never seeks")
            controller.play()
        }
    }

    func testPauseAfterTheNewClipIsShownKeepsIt() async throws {
        let clips = try deviceDurations.enumerated().map { try clip($0.offset, duration600: $0.element) }
        await readyController(clips)
        controller.play()
        controller.engineWillDisplay(t(11120))
        engine.currentTime = t(11121)   // the refresh happened: Clip 6's first frame is on screen
        controller.pause()
        XCTAssertEqual(controller.activeClipID, clips[5].id)
        XCTAssertEqual(followed, [clips[5].id], "no step back, no second change")
    }

    func testEditingHoldAndBackgroundInsideThePreparedWindowSettleToo() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.engineWillDisplay(t(600))
        engine.currentTime = t(598)
        controller.setHeldByEditing(true)
        XCTAssertEqual(controller.activeClipID, clips[0].id, "an edit that holds playback sees the Clip on screen")
        controller.setHeldByEditing(false)
        controller.play()
        controller.engineWillDisplay(t(600))
        engine.currentTime = t(599)
        controller.appDidLeaveForeground()
        XCTAssertEqual(controller.activeClipID, clips[0].id)
    }

    func testPauseWhileAlreadyStoppedDoesNotConsultThePlayer() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.selectClip(clips[1].id)
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        engine.currentTime = t(10)   // stale reading must not move a paused selection
        controller.pause()
        XCTAssertEqual(controller.activeClipID, clips[1].id)
    }

    func testDisplayRefreshFollowIsInactiveWhilePausedScrubbingOrSeeking() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await readyController(clips)
        controller.engineWillDisplay(t(700))
        XCTAssertEqual(controller.activeClipID, clips[0].id, "paused: no display-refresh follow")
        controller.play()
        controller.beginScrub()
        controller.engineWillDisplay(t(700))
        XCTAssertEqual(controller.activeClipID, clips[0].id, "scrubbing: the drag owns the position")
        controller.endScrub()
        controller.engineWillDisplay(t(700))
        XCTAssertEqual(controller.activeClipID, clips[0].id, "a pending seek owns the position")
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        controller.engineWillDisplay(t(700))
        XCTAssertEqual(controller.activeClipID, clips[1].id)
    }

    func testFirstReachableRefreshUsesTheTargetUnlessTheCallbackIsLate() {
        let period = 1.0 / 60
        // On time: the callback runs shortly after the refresh; changes made now show at the target.
        XCTAssertEqual(AVPreviewPlaybackEngine.firstReachableRefresh(timestamp: 10, target: 10 + period, now: 10.001), 10 + period, accuracy: 1e-9)
        // Late (after the target): the next refresh still ahead.
        XCTAssertEqual(AVPreviewPlaybackEngine.firstReachableRefresh(timestamp: 10, target: 10 + period, now: 10 + period + 0.0007),
                       10 + 2 * period, accuracy: 1e-9)
        XCTAssertEqual(AVPreviewPlaybackEngine.firstReachableRefresh(timestamp: 10, target: 10 + period, now: 10 + 2.5 * period),
                       10 + 3 * period, accuracy: 1e-9)
        // 120 Hz ProMotion: the grid comes from the link itself.
        let fast = 1.0 / 120
        XCTAssertEqual(AVPreviewPlaybackEngine.firstReachableRefresh(timestamp: 5, target: 5 + fast, now: 5.002), 5 + fast, accuracy: 1e-9)
    }

    /// Without the DEBUG `-previewSyncMode` argument the preview uses UIKit's estimated presentation time and
    /// starts the follow scroll in the selection's own UI update; the other modes exist only for measurement.
    func testDefaultSyncModeUsesPresentationTimeAndSameUpdateFollow() {
        XCTAssertEqual(PreviewSyncMode.current, .presentation)
        XCTAssertTrue(PreviewSyncMode.presentation.usesUpdateLink)
        XCTAssertTrue(PreviewSyncMode.presentation.followsInSameUpdate)
        XCTAssertTrue(PreviewSyncMode.updateLink.usesUpdateLink)
        XCTAssertFalse(PreviewSyncMode.updateLink.followsInSameUpdate)
        XCTAssertFalse(PreviewSyncMode.baseline.usesUpdateLink)
        XCTAssertFalse(PreviewSyncMode.baseline.followsInSameUpdate)
    }

    func testVisibleFrameIsTheGridFrameAtOrBeforeTheTime() {
        let grid = VideoCompositionBuilder.frameDuration
        XCTAssertEqual(EditorPreviewController.visibleFrame(at: t(17577), frameDuration: grid), t(17560), "8 → 9 start is between frames")
        XCTAssertEqual(EditorPreviewController.visibleFrame(at: t(17580), frameDuration: grid), t(17580))
        XCTAssertEqual(EditorPreviewController.visibleFrame(at: t(11118), frameDuration: grid), t(11100), "5 → 6 start is between frames")
        XCTAssertEqual(EditorPreviewController.visibleFrame(at: t(11120), frameDuration: grid), t(11120))
        XCTAssertEqual(EditorPreviewController.visibleFrame(at: .zero, frameDuration: grid), .zero)
    }

    func testPlaybackDrivenSelectionNeverSeeksOrInterrupts() async throws {
        // The Editor applies the followed selection, and its selection observer hands it back to `selectClip`.
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await readyController(clips)
        controller.onActiveClipChange = { [unowned self] id in
            self.followed.append(id)
            self.controller.selectClip(id)
        }
        controller.play()
        let seeksBefore = engine.seeks.count, pausesBefore = engine.pauseCount
        for value in stride(from: Int64(0), through: 1790, by: 10) { controller.engineWillDisplay(t(value)) }
        for value in stride(from: Int64(0), through: 1790, by: 30) { controller.engineDidUpdateTime(t(value)) }
        XCTAssertEqual(followed, [clips[1].id, clips[2].id])
        XCTAssertEqual(engine.seeks.count, seeksBefore, "no seek from a followed selection")
        XCTAssertEqual(engine.pauseCount, pausesBefore, "no interruption")
        XCTAssertTrue(controller.isPlaying)
    }

    // MARK: Timeline viewport follow — centred tracking (cells 44 pt, spacing 4 → slot i at 48·i)

    private func slot(_ index: Int) -> CGRect { CGRect(x: CGFloat(index) * 48, y: 0, width: 44, height: 78) }
    /// Nine cells plus the strip's 8 pt trailing padding.
    private let stripContent: CGFloat = 9 * 48 - 4 + 8

    /// The offset the strip ends at for each Clip of nine, played in order from the leading edge.
    private func followedOffsets(viewport: CGFloat) -> [CGFloat] {
        var offset: CGFloat = 0
        return (0..<9).map { index in
            if let target = TimelineFollowPolicy.targetOffset(active: slot(index), offset: offset, viewport: viewport, content: stripContent) {
                offset = target
            }
            return offset
        }
    }

    func testCentredFollowOnAFiveClipViewport() {
        // iPhone 12: about five cells visible.
        let viewport: CGFloat = 5 * 48
        let offsets = followedOffsets(viewport: viewport)
        XCTAssertEqual(Array(offsets[0...2]), [0, 0, 0], "Clips 1–3 keep the strip at its leading edge")
        for index in 3...6 {
            XCTAssertEqual(slot(index).midX - offsets[index], viewport / 2, "Clip \(index + 1) is centred")
        }
        XCTAssertEqual(offsets[7], stripContent - viewport, "Clip 8 clamps at the trailing edge")
        XCTAssertEqual(offsets[8], stripContent - viewport, "Clip 9 stays at the trailing edge")
        XCTAssertNotEqual(slot(7).midX - offsets[7], viewport / 2, "Clip 7 is the last centred Clip")
        for index in 7...8 { XCTAssertLessThanOrEqual(slot(index).maxX, offsets[index] + viewport, "Clip \(index + 1) fully visible") }
    }

    func testCentredFollowClampsWithoutEmptySpaceOnEveryWidth() {
        for viewport in stride(from: CGFloat(150), through: 460, by: 17) {
            let offsets = followedOffsets(viewport: viewport)
            for (index, offset) in offsets.enumerated() {
                XCTAssertGreaterThanOrEqual(offset, 0, "no space before the first Clip (\(viewport) pt)")
                XCTAssertLessThanOrEqual(offset, max(0, stripContent - viewport), "no space after the last Clip (\(viewport) pt)")
                let centred = slot(index).midX - offset == viewport / 2
                let clamped = offset == 0 || offset == max(0, stripContent - viewport)
                XCTAssertTrue(centred || clamped, "Clip \(index + 1) at \(viewport) pt: centred unless clamped")
                XCTAssertGreaterThanOrEqual(slot(index).minX, offset, "Clip \(index + 1) at \(viewport) pt fully visible")
                XCTAssertLessThanOrEqual(slot(index).maxX, offset + viewport, "Clip \(index + 1) at \(viewport) pt fully visible")
            }
        }
    }

    func testCentredFollowDoesNotMoveWhenAlreadyCentredOrUnmeasured() {
        XCTAssertNil(TimelineFollowPolicy.targetOffset(active: slot(4), offset: 214 - 120, viewport: 240, content: stripContent),
                     "the same Clip again needs no scroll (no per-tick scrolling)")
        XCTAssertNil(TimelineFollowPolicy.targetOffset(active: slot(0), offset: 0, viewport: 240, content: stripContent))
        XCTAssertNil(TimelineFollowPolicy.targetOffset(active: slot(4), offset: 0, viewport: 0, content: stripContent))
        XCTAssertEqual(TimelineFollowPolicy.targetOffset(active: slot(1), offset: 150, viewport: 240, content: stripContent), 0,
                       "back to an early Clip returns to the leading edge")
        XCTAssertNil(TimelineFollowPolicy.targetOffset(active: slot(2), offset: 0, viewport: 600, content: stripContent),
                     "a strip wider than its content never scrolls")
    }

    func testSelectingAClipSeeksToItsStartAndIgnoresStaleTicks() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600), try clip(2, duration600: 600)]
        await readyController(clips)
        controller.play()
        controller.selectClip(clips[2].id)
        XCTAssertEqual(engine.seeks.last, t(1200))
        XCTAssertEqual(controller.currentTime, t(1200))
        controller.engineDidUpdateTime(t(100))   // the player still reports the old position
        XCTAssertEqual(controller.activeClipID, clips[2].id)
        XCTAssertEqual(controller.currentTime, t(1200))
        XCTAssertTrue(followed.isEmpty, "a user selection is not echoed back")
        XCTAssertTrue(controller.isPlaying, "selection keeps play / pause")
        XCTAssertFalse(controller.isEngineRunning, "the engine holds until the seek settles")
        engine.completeSeek()
        XCTAssertTrue(controller.isEngineRunning)
        controller.engineDidUpdateTime(t(1230))
        XCTAssertEqual(controller.currentTime, t(1230))
    }

    func testASeekCompletionFromAnInvalidatedCompositionIsIgnored() async throws {
        let a = try clip(0, duration600: 600), b = try clip(1, duration600: 600)
        await readyController([a, b])
        controller.selectClip(b.id)
        XCTAssertEqual(engine.pendingSeekCount, 1)
        controller.update(plan: plan([b, a], selected: b.id), selectedClipID: b.id)   // reorder → rebuild
        await settle { self.controller.phase == .ready }
        let seeksAfterRebuild = engine.seeks.count
        engine.completeSeek()   // completion of the seek issued against the old composition
        XCTAssertEqual(engine.seeks.count, seeksAfterRebuild, "the stale completion starts nothing")
        XCTAssertEqual(controller.activeClipID, b.id)
        XCTAssertEqual(controller.currentTime, .zero, "after the rebuild the selected Clip is first")
    }

    func testRebuildStartsAtTheSelectedClip() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 900), try clip(2, duration600: 600)]
        controller.update(plan: plan(clips, selected: clips[2].id), selectedClipID: clips[2].id)
        XCTAssertEqual(controller.currentTime, t(1500))
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(engine.seeks.last, t(1500))
        XCTAssertEqual(controller.activeClipID, clips[2].id)
    }

    // MARK: Eligibility presentation

    func testBlockedProjectPlaysOnlyTheSelectedHealthyClip() async throws {
        let a = try clip(0, duration600: 600), b = try clip(1, duration600: 900)
        controller.update(plan: plan([a, b], unavailable: [a.id], selected: b.id), selectedClipID: b.id)
        XCTAssertEqual(controller.eligibility, .selectedClipOnly(b.id))
        XCTAssertEqual(controller.duration, t(900))
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(engine.loaded.last?.clips.map(\.clipID), [b.id])
        controller.update(plan: plan([a, b], unavailable: [a.id], selected: a.id), selectedClipID: a.id)
        XCTAssertEqual(controller.eligibility, .blocked)
        XCTAssertEqual(controller.phase, .idle)
        XCTAssertFalse(controller.canTogglePlayback)
        XCTAssertFalse(engine.isLoaded)
    }

    func testEmptyProjectDisablesTransport() {
        controller.update(plan: plan([], selected: nil), selectedClipID: nil)
        XCTAssertEqual(controller.eligibility, .empty)
        XCTAssertEqual(controller.phase, .idle)
        XCTAssertFalse(controller.canTogglePlayback)
        XCTAssertFalse(controller.canScrub)
        controller.play()
        XCTAssertEqual(engine.playCount, 0)
    }

    // MARK: Media usage and cleanup gating

    func testCleanupWaitsForPreviewUsageAndProceedsAfterRelease() async throws {
        let thumbnailsIdle = PreviewMediaUsageRegistry()
        let consumers = CompositeProjectMediaConsumers(consumers: [thumbnailsIdle, usage])
        let clips = [try clip(0, duration600: 600)]
        await readyController(clips)
        let path = try RelativeMediaPath("Media/0.mov")
        let busy = await consumers.awaitIdle(for: [path], timeout: .milliseconds(60))
        XCTAssertFalse(busy, "a file under a live preview is never cleaned up")
        let unrelated = await consumers.awaitIdle(for: [try RelativeMediaPath("Media/other.mov")], timeout: .milliseconds(60))
        XCTAssertTrue(unrelated)
        controller.suspend()
        let idle = await consumers.awaitIdle(for: [path], timeout: .seconds(2))
        XCTAssertTrue(idle)
    }

    func testRegistryReleaseIsIdempotent() async throws {
        let token = UUID()
        await usage.register([try RelativeMediaPath("Media/x.mov")], token: token)
        await usage.release(token)
        await usage.release(token)
        await usage.release(UUID())
        let count = await usage.activeTokenCount
        XCTAssertEqual(count, 0)
    }

    func testSuspendedControllerRebuildsOnTheNextUpdate() async throws {
        let clips = [try clip(0, duration600: 600)]
        await readyController(clips)
        controller.suspend()
        controller.update(plan: plan(clips, selected: clips[0].id), selectedClipID: clips[0].id)
        await settle { self.controller.phase == .ready }
        XCTAssertEqual(engine.loaded.count, 2)
    }
}
