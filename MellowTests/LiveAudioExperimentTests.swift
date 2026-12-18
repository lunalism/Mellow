#if DEBUG
import AVFoundation
import XCTest
@testable import Mellow

/// EXPERIMENT (branch `experiment/live-audio-gain`): the Option A real-time gain processor, its equivalence with the
/// committed mix, and the `smoothAuto` splice.
final class LiveAudioExperimentTests: XCTestCase {
    private let rate = 48_000.0

    /// Renders `seconds` of constant 1.0 (mono) through `processor` in 512-frame buffers from `start`; returns the gains.
    private func run(_ processor: LiveGainProcessor, from start: Double, seconds: Double, discontinuityFirst: Bool = false) -> [Float] {
        var out: [Float] = []
        let total = Int(seconds * rate)
        var done = 0
        while done < total {
            let count = min(512, total - done)
            var buffer = [Float](repeating: 1, count: count)
            processor.processForTesting(&buffer, channels: 1, start: start + Double(done) / rate, discontinuity: discontinuityFirst && done == 0)
            out.append(contentsOf: buffer)
            done += count
        }
        return out
    }

    func testCommittedZeroCanBeRaisedSmoothlyAndLoweredAgain() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [0])
        XCTAssertEqual(run(processor, from: 0, seconds: 0.05).max(), 0, "a committed 0 is silence")
        processor.setTargets([1])
        let rising = run(processor, from: 0.05, seconds: 0.2)
        let tau = Int(LiveGainProcessor.smoothing * rate)
        XCTAssertEqual(rising[tau], 1 - exp(-1), accuracy: 0.02, "one time constant: ~63 %")
        XCTAssertGreaterThan(rising[Int(0.1 * rate)], 0.99, "settled within 100 ms")
        let largestStep = zip(rising, rising.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        XCTAssertLessThan(largestStep, 0.0015, "no sample-to-sample jump (0→100 % in one move)")
        processor.setTargets([0])
        let falling = run(processor, from: 0.25, seconds: 0.2)
        XCTAssertLessThan(falling[Int(0.1 * rate)], 0.01)
        XCTAssertEqual(falling.last ?? 1, 0, accuracy: 1e-4)
    }

    func testClipBoundaryStepsAtOnceLikeTheCommittedMix() {
        let processor = LiveGainProcessor(spans: [(0, 1), (1, 2)], initial: [0.2, 1])
        let gains = run(processor, from: 0.9, seconds: 0.2)
        let boundary = Int(0.1 * rate)
        XCTAssertEqual(gains[boundary - 2], 0.2, accuracy: 1e-6)
        XCTAssertEqual(gains[boundary + 1], 1, accuracy: 1e-6, "the next Clip's own level, no glide across the cut")
    }

    func testAChangeToAnotherClipAppliesExactlyWhenItIsReached() {
        let processor = LiveGainProcessor(spans: [(0, 1), (1, 2)], initial: [1, 1])
        _ = run(processor, from: 0.5, seconds: 0.2)
        processor.setTargets([1, 0])   // the next Clip muted while the first plays
        let gains = run(processor, from: 0.7, seconds: 0.5)
        XCTAssertEqual(gains[Int(0.25 * rate)], 1, accuracy: 1e-6, "the playing Clip is untouched")
        XCTAssertEqual(gains[Int(0.35 * rate)], 0, accuracy: 1e-6, "the muted Clip is silent from its first sample")
    }

    func testASeekLandsOnTheTargetWithoutAGlide() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [1])
        _ = run(processor, from: 0, seconds: 0.1)
        processor.setTargets([0.25])
        let gains = run(processor, from: 5, seconds: 0.01, discontinuityFirst: true)
        XCTAssertEqual(gains[0], 0.25, accuracy: 1e-6)
        XCTAssertEqual(processor.discontinuities.load(ordering: .relaxed), 1)
    }

    func testRapidBidirectionalMovesStayInRangeWithoutJumpsAndSettle() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [0.16])
        var all: [Float] = []
        var t = 0.0
        for index in 0..<50 {
            processor.setTargets([index % 2 == 0 ? 1 : 0])
            all += run(processor, from: t, seconds: 0.04)
            t += 0.04
        }
        processor.setTargets([0.49])
        all += run(processor, from: t, seconds: 0.2)
        XCTAssertGreaterThanOrEqual(all.min() ?? -1, 0)
        XCTAssertLessThanOrEqual(all.max() ?? 2, 1)
        XCTAssertLessThan(zip(all, all.dropFirst()).map { abs($1 - $0) }.max() ?? 1, 0.0015)
        XCTAssertEqual(all.last ?? 0, 0.49, accuracy: 1e-3)
    }

    func testInterleavedChannelsShareTheGain() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [0.5])
        var stereo = [Float](repeating: 1, count: 1024)
        processor.processForTesting(&stereo, channels: 2, start: 0)
        for frame in 0..<512 { XCTAssertEqual(stereo[frame * 2], stereo[frame * 2 + 1]) }
        XCTAssertEqual(stereo[0], 0.5, accuracy: 1e-6)
    }

    // MARK: Equivalence with the committed mix (and the future Export)

    private func layout(peaks: [Float], project: Double = 70, track: Double = 30) -> (PreviewAudioLayout, [UUID]) {
        let ids = peaks.map { _ in UUID() }
        let each = project / Double(peaks.count)
        let segments = zip(ids, peaks).enumerated().map { index, entry in
            ProjectAudioMixPlan.Segment(clipID: entry.0, start: Double(index) * each, duration: each, peak: entry.1)
        }
        let layout = PreviewAudioLayout(clipTrackID: 1, musicTrackIDs: [2, 3], segments: segments, clipsWithoutAudio: [], musicTrackID: "x",
                                        musicTimeline: MusicTimeline(projectDuration: project, trackDuration: track), musicPeak: 0.9,
                                        isMusicUnavailable: false)
        return (layout, ids)
    }

    func testEnvelopeTimesTapGainEqualsTheCommittedMixForEveryLevel() throws {
        for peaks in [[Float(0.3), 0.5, 0.1], [0.95, 0.9, 0.8]] {   // quiet, and loud enough to need headroom
            let (layout, ids) = layout(peaks: peaks)
            let timeline = try XCTUnwrap(layout.musicTimeline)
            for clipVolume in [0, 1, 40, 100] {
                for musicVolume in [0, 1, 40, 100] {
                    let levels = PreviewAudioLevels(clipVolumes: [ids[0]: clipVolume, ids[1]: 100 - clipVolume / 2], musicVolume: musicVolume)
                    let plan = layout.plan(levels: levels)
                    let gains = LiveAudioRig.tapGains(layout: layout, levels: levels)
                    XCTAssertEqual(gains.clips, plan.clipSteps.map(\.gain), "Clip \(clipVolume) / music \(musicVolume)")
                    for layer in 0..<2 {
                        let envelope = LiveAudioRig.envelope(timeline: timeline, layer: layer)
                        let committed = plan.musicRamps[layer]
                        XCTAssertEqual(envelope.count, committed.count)
                        for (unit, ramp) in zip(envelope, committed) {
                            XCTAssertEqual(unit.start, ramp.start)
                            XCTAssertEqual(unit.end, ramp.end)
                            XCTAssertEqual(unit.from * gains.music, ramp.from, accuracy: 1e-6)
                            XCTAssertEqual(unit.to * gains.music, ramp.to, accuracy: 1e-6)
                        }
                    }
                }
            }
        }
    }

    func testSpliceKeepsTheOldLevelUntilTheChangeAndTheNewOneAfter() throws {
        let (layout, _) = layout(peaks: [0.3, 0.3])
        let old = layout.plan(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: 20)).musicRamps[0]
        let new = layout.plan(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: 80)).musicRamps[0]
        for t in [0.5, 10, 28.5] {   // fade-in, steady, crossfade
            let spliced = LiveAudioSplice.splice(old: old, new: new, at: t, duration: 0.08)
            for (a, b) in zip(spliced, spliced.dropFirst()) { XCTAssertEqual(a.end, b.start, accuracy: 1e-9, "contiguous at \(t)") }
            XCTAssertEqual(LiveAudioSplice.level(spliced, at: t - 0.2), LiveAudioSplice.level(old, at: t - 0.2), accuracy: 1e-5)
            XCTAssertEqual(LiveAudioSplice.level(spliced, at: t), LiveAudioSplice.level(old, at: t), accuracy: 1e-5)
            XCTAssertEqual(LiveAudioSplice.level(spliced, at: t + 0.08), LiveAudioSplice.level(new, at: t + 0.08), accuracy: 1e-5)
            XCTAssertEqual(LiveAudioSplice.level(spliced, at: t + 1), LiveAudioSplice.level(new, at: t + 1), accuracy: 1e-5)
        }
    }

    func testAutoVolumeTriangle() {
        XCTAssertEqual(LiveAudioMode.autoMusicVolume(elapsed: 0), 20)
        XCTAssertEqual(LiveAudioMode.autoMusicVolume(elapsed: 1), 80)
        XCTAssertEqual(LiveAudioMode.autoMusicVolume(elapsed: 0.5), 50)
        XCTAssertEqual(LiveAudioMode.autoMusicVolume(elapsed: 2), 20)
    }
}
#endif
