import AVFoundation
import XCTest
@testable import Mellow

/// ADR-057 live levels through persistent taps: the real-time gain processor and its equivalence with the committed
/// mix (`ProjectAudioMixPlan`, shared with the future Export).
final class PreviewLiveAudioTests: XCTestCase {
    private let rate = 48_000.0
    private var glideFrames: Int { Int((LiveGainProcessor.glide * rate).rounded()) }

    /// Constant 1.0 (mono) through `processor` in 512-frame buffers from `start`: the applied gain per frame.
    private func run(_ processor: LiveGainProcessor, from start: Double, seconds: Double, discontinuityFirst: Bool = false) -> [Float] {
        var out: [Float] = []
        let total = Int((seconds * rate).rounded())
        var done = 0
        while done < total {
            let count = min(512, total - done)
            var buffer = [Float](repeating: 1, count: count)
            processor.processForTesting(&buffer, channels: 1, start: start + Double(done) / rate, discontinuity: discontinuityFirst && done == 0)
            out += buffer
            done += count
        }
        return out
    }

    private func largestStep(_ gains: [Float]) -> Float { zip(gains, gains.dropFirst()).map { abs($1 - $0) }.max() ?? 0 }

    func testACommittedZeroCanBeRaisedAndLoweredWithAGlideAndNoJump() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [0])
        XCTAssertEqual(run(processor, from: 0, seconds: 0.05, discontinuityFirst: true).max(), 0, "a committed 0 is silence")
        processor.setTargets([1])
        let rising = run(processor, from: 0.05, seconds: 0.1)
        XCTAssertEqual(rising[glideFrames / 2], 0.5, accuracy: 0.01, "halfway through the glide")
        XCTAssertEqual(rising[glideFrames + 1], 1, "reached after \(LiveGainProcessor.glide) s")
        XCTAssertEqual(rising.last, 1)
        XCTAssertLessThan(largestStep(rising), 1.01 / Float(glideFrames), "0 → 100 % without a sample-to-sample jump")
        processor.setTargets([0])
        let falling = run(processor, from: 0.15, seconds: 0.1)
        XCTAssertEqual(falling[glideFrames + 1], 0)
        XCTAssertLessThan(largestStep(falling), 1.01 / Float(glideFrames))
    }

    func testABoundaryInsideABufferStepsAtOnceLikeTheCommittedMix() {
        let processor = LiveGainProcessor(spans: [(0, 1), (1, 2)], initial: [0.2, 1])
        let gains = run(processor, from: 0.99, seconds: 0.02, discontinuityFirst: true)   // the cut is mid-buffer
        let cut = Int((0.01 * rate).rounded())
        XCTAssertEqual(gains[cut - 1], 0.2, accuracy: 1e-6)
        XCTAssertEqual(gains[cut], 1, accuracy: 1e-6, "the next Clip's own level from its first sample, no glide across the cut")
    }

    func testAChangeToAnotherClipAppliesExactlyWhenItIsReached() {
        let processor = LiveGainProcessor(spans: [(0, 1), (1, 2)], initial: [1, 1])
        _ = run(processor, from: 0.5, seconds: 0.2, discontinuityFirst: true)
        processor.setTargets([1, 0])
        let gains = run(processor, from: 0.7, seconds: 0.5)
        XCTAssertEqual(gains[Int(0.29 * rate)], 1, "the playing Clip is untouched")
        XCTAssertEqual(gains[Int(0.31 * rate)], 0, "the muted Clip is silent from its first sample")
    }

    func testASeekLandsOnTheTargetWithoutAGlide() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [1])
        _ = run(processor, from: 0, seconds: 0.1, discontinuityFirst: true)
        processor.setTargets([0.25])
        XCTAssertEqual(run(processor, from: 5, seconds: 0.01, discontinuityFirst: true).first ?? 0, 0.25, accuracy: 1e-6)
        processor.setTargets([0.5])
        XCTAssertEqual(run(processor, from: 2, seconds: 0.01).first ?? 0, 0.5, accuracy: 1e-6, "a jump in time is a restart too")
    }

    func testRapidBidirectionalMovesStayInRangeWithoutJumpsAndSettle() {
        let processor = LiveGainProcessor(spans: [(0, 10)], initial: [0.16])
        var all = run(processor, from: 0, seconds: 0.01, discontinuityFirst: true)
        var t = 0.01
        for index in 0..<60 {
            processor.setTargets([index % 2 == 0 ? 1 : 0])
            all += run(processor, from: t, seconds: 0.008)   // faster than the glide
            t += 0.008
        }
        processor.setTargets([0.49])
        all += run(processor, from: t, seconds: 0.1)
        XCTAssertGreaterThanOrEqual(all.min() ?? -1, 0)
        XCTAssertLessThanOrEqual(all.max() ?? 2, 1)
        XCTAssertLessThan(largestStep(all), 1.01 / Float(glideFrames))
        XCTAssertEqual(all.last ?? 0, 0.49, accuracy: 1e-6)
    }

    func testInterleavedAndSeparateChannelBuffersGetTheSameGain() {
        let interleaved = LiveGainProcessor(spans: [(0, 10)], initial: [0.5])
        var stereo = [Float](repeating: 1, count: 1024)
        interleaved.processForTesting(&stereo, channels: 2, start: 0, discontinuity: true)
        XCTAssertTrue(stereo.allSatisfy { $0 == 0.5 })

        let separate = LiveGainProcessor(spans: [(0, 10)], initial: [0.25])
        var left = [Float](repeating: 1, count: 512), right = [Float](repeating: -1, count: 512)
        left.withUnsafeMutableBytes { l in
            right.withUnsafeMutableBytes { r in
                let list = AudioBufferList.allocate(maximumBuffers: 2)
                list[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(l.count), mData: l.baseAddress)
                list[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(r.count), mData: r.baseAddress)
                separate.process(list.unsafeMutablePointer, frameCount: 512, start: 0, discontinuity: true)
                free(list.unsafeMutablePointer)
            }
        }
        XCTAssertTrue(left.allSatisfy { $0 == 0.25 })
        XCTAssertTrue(right.allSatisfy { $0 == -0.25 })
    }

    func testUnitGainLeavesSamplesBitIdenticalAndGapsUntouched() {
        let processor = LiveGainProcessor(spans: [(0, 1), (2, 3)], initial: [1, 0])
        let input = (0..<4800).map { Float(sin(Double($0) * 0.1)) * 0.7 }
        var unity = input
        processor.processForTesting(&unity, channels: 1, start: 0.5, discontinuity: true)
        XCTAssertEqual(unity, input, "a settled 100 % touches no sample")
        var gap = input
        processor.processForTesting(&gap, channels: 1, start: 1.5, discontinuity: true)
        XCTAssertEqual(gap, input, "between segments nothing is applied")
    }

    /// Segment-level vDSP work: a stereo 4096-frame buffer across a Clip boundary during a glide.
    func testProcessingCost() {
        let spans = (0..<40).map { (Double($0), Double($0 + 1)) }
        let processor = LiveGainProcessor(spans: spans, initial: [Float](repeating: 0.4, count: 40))
        var buffer = [Float](repeating: 0.3, count: 8192)
        var t = 0.0
        measure {
            for index in 0..<100 {
                processor.setTargets([Float](repeating: index % 2 == 0 ? 0.9 : 0.1, count: 40))
                processor.processForTesting(&buffer, channels: 2, start: t)
                t += 4096 / rate
            }
        }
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
                    let gains = PreviewLiveAudio.tapGains(layout: layout, levels: levels)
                    XCTAssertEqual(gains.clips, plan.clipSteps.map(\.gain), "Clip \(clipVolume) / music \(musicVolume)")
                    for layer in 0..<2 {
                        let envelope = PreviewLiveAudio.envelope(timeline: timeline, layer: layer)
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
}
