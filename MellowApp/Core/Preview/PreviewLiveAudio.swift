import Accelerate
import AVFoundation
import Darwin
import Foundation
import MediaToolbox

/// ADR-057 live preview levels without replacing the player item's audio mix.
///
/// Measured on iPhone 12 (2026-12-18): replacing `AVPlayerItem.audioMix` during playback with a mix whose levels
/// differ makes the audible output crackle, stutter and sound muffled (smooth ramps inside the replacement did not
/// help; replacing with an identical mix was clean). So a built composition gets ONE mix, installed when it loads: the
/// fixed timeline envelopes (music fades, repetitions, crossfades at unit gain; the original-sound track's Project end
/// fade at unit gain, ADR-057 Revision 3)
/// plus a persistent audio processing tap per audio track. Volume changes are absolute gains sent to the taps, which
/// glide to them; nothing is replaced while a slider moves. Settled, envelope × tap gain equals the committed mix of the
/// same levels (`ProjectAudioMixPlan`, shared with the future Export).
@MainActor
final class PreviewLiveAudio {
    let mix: AVAudioMix
    let clipGain: LiveGainProcessor?
    let musicGains: [LiveGainProcessor]
    private let layout: PreviewAudioLayout

    /// Nil when the composition has no audio track or a tap cannot be created (the caller falls back to mixes).
    init?(layout: PreviewAudioLayout, levels: PreviewAudioLevels) {
        self.layout = layout
        let gains = Self.tapGains(layout: layout, levels: levels)
        var parameters: [AVAudioMixInputParameters] = []
        var clipGain: LiveGainProcessor?
        if let clipTrackID = layout.clipTrackID, !layout.segments.isEmpty {
            let processor = LiveGainProcessor(spans: layout.segments.map { ($0.start, $0.start + $0.duration) }, initial: gains.clips)
            guard let tap = LiveGainTap.make(processor) else { return nil }
            let clip = AVMutableAudioMixInputParameters()
            clip.trackID = clipTrackID
            clip.audioTapProcessor = tap
            // ADR-057 Revision 3: the fixed end-fade envelope at unit gain (the tap carries each Clip's level).
            PreviewAudioLayout.setRamps(Self.clipEnvelope(layout: layout), on: clip)
            parameters.append(clip)
            clipGain = processor
        }
        var musicGains: [LiveGainProcessor] = []
        if let timeline = layout.musicTimeline {
            let end = max(timeline.projectDuration, 0.001)
            for (layer, trackID) in layout.musicTrackIDs.enumerated() {
                let processor = LiveGainProcessor(spans: [(0, end)], initial: [gains.music])
                guard let tap = LiveGainTap.make(processor) else { return nil }
                let music = AVMutableAudioMixInputParameters()
                music.trackID = trackID
                music.audioTapProcessor = tap
                let envelope = Self.envelope(timeline: timeline, layer: layer)
                if envelope.isEmpty { music.setVolume(0, at: .zero) }
                for ramp in envelope {
                    let start = CMTime(seconds: ramp.start, preferredTimescale: 48_000), stop = CMTime(seconds: ramp.end, preferredTimescale: 48_000)
                    guard CMTimeCompare(stop, start) > 0 else { continue }
                    music.setVolumeRamp(fromStartVolume: ramp.from, toEndVolume: ramp.to, timeRange: CMTimeRange(start: start, end: stop))
                }
                parameters.append(music)
                musicGains.append(processor)
            }
        }
        guard !parameters.isEmpty else { return nil }
        let mutable = AVMutableAudioMix()
        mutable.inputParameters = parameters
        guard let mix = mutable.copy() as? AVAudioMix else { return nil }
        self.mix = mix
        self.clipGain = clipGain
        self.musicGains = musicGains
    }

    /// The fixed original-sound envelope: the Project end fade (ADR-057 Revision 3) at unit gain, split exactly like
    /// the committed `ProjectAudioMixPlan.clipRamps`; all 1 when the timeline is not a whole Project.
    nonisolated static func clipEnvelope(layout: PreviewAudioLayout) -> [AudioGainRamp] {
        let spans = layout.segments.map { (start: $0.start, end: $0.start + $0.duration) }
        guard layout.fadesAtProjectEnd else { return [] }
        let fade = SourceEndFade(projectDuration: spans.map(\.end).max() ?? 0)
        return fade.ramps(spans: spans, gains: Array(repeating: 1, count: spans.count))
    }

    /// The fixed music envelope of `layer` (fades, repetitions, crossfades) at unit gain.
    nonisolated static func envelope(timeline: MusicTimeline, layer: Int) -> [AudioGainRamp] { timeline.ramps(layer: layer, gain: 1) }

    /// The tap gains for `levels` (absolute, never ratios to a committed value): each Clip's gain × headroom, and the
    /// music gain × headroom.
    nonisolated static func tapGains(layout: PreviewAudioLayout, levels: PreviewAudioLevels) -> (clips: [Float], music: Float) {
        let plan = layout.plan(levels: levels)
        return (plan.clipSteps.map(\.gain), plan.musicGain * plan.headroom)
    }

    /// New levels: no mix replacement, no seek, no rebuild.
    func apply(_ levels: PreviewAudioLevels) {
        let gains = Self.tapGains(layout: layout, levels: levels)
        clipGain?.setTargets(gains.clips)
        for processor in musicGains { processor.setTargets([gains.music]) }
    }
}

// MARK: - Real-time gain

/// Gain per composition-time segment, applied inside an audio tap (the Clips of the original-sound track; one
/// whole-timeline segment for a music layer).
///
/// - Targets are absolute and written by a non-real-time thread under a lock; the audio thread takes them with a
///   try-lock (a busy lock keeps the previous targets for one buffer — it never waits).
/// - A changed target of the playing segment is reached by a linear glide of `glide` seconds (no step, no zipper).
/// - Entering another segment, a seek or any other discontinuity lands on that segment's target at once — the
///   committed mix's constant-per-Clip steps.
/// - Work is per run of frames inside one segment (boundaries precomputed as times), with vDSP for the multiply;
///   a settled unit gain touches no sample.
/// - The audio thread allocates nothing, takes no blocking lock and logs nothing.
final class LiveGainProcessor: @unchecked Sendable {
    /// Glide length of a level change.
    static let glide = 0.015

    let segmentCount: Int
    private let starts: UnsafeMutableBufferPointer<Double>
    private let ends: UnsafeMutableBufferPointer<Double>
    // Written by the Main Actor under `lock`.
    private let shared: UnsafeMutableBufferPointer<Float>
    private let sharedVersion: UnsafeMutablePointer<UInt64>
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    // Audio-thread state.
    private let targets: UnsafeMutableBufferPointer<Float>
    private var seenVersion: UInt64 = 0
    private var cursor = 0
    private var active = -1
    private var gain: Float = 1
    private var glideTarget: Float = 1
    private var glideStep: Float = 0
    private var glideLeft = 0
    private var expectedNext = Double.nan
    private var sampleRate = 48_000.0
    private var glideFrames = 720
    private var formatSupported = true

    /// `spans`: (start, end) composition seconds, sorted and non-overlapping; `initial`: one gain per span.
    init(spans: [(Double, Double)], initial: [Float]) {
        precondition(!spans.isEmpty && spans.count == initial.count)
        segmentCount = spans.count
        starts = .allocate(capacity: spans.count)
        ends = .allocate(capacity: spans.count)
        shared = .allocate(capacity: spans.count)
        targets = .allocate(capacity: spans.count)
        sharedVersion = .allocate(capacity: 1)
        sharedVersion.initialize(to: 0)
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        for (index, span) in spans.enumerated() {
            starts[index] = span.0
            ends[index] = span.1
            shared[index] = initial[index]
            targets[index] = initial[index]
        }
        prepare(sampleRate: 48_000, isFloat: true)
    }

    deinit {
        starts.deallocate(); ends.deallocate(); shared.deallocate(); targets.deallocate()
        sharedVersion.deallocate()
        lock.deinitialize(count: 1)
        lock.deallocate()
    }

    /// Non-real-time: new absolute targets, one per segment.
    func setTargets(_ values: [Float]) {
        os_unfair_lock_lock(lock)
        for index in 0..<min(values.count, segmentCount) { shared[index] = values[index] }
        sharedVersion.pointee &+= 1
        os_unfair_lock_unlock(lock)
    }

    /// Tap `prepare` (not real-time): the processing format. Anything but 32-bit float passes through unchanged.
    func prepare(sampleRate: Double, isFloat: Bool) {
        self.sampleRate = sampleRate > 0 ? sampleRate : 48_000
        glideFrames = max(1, Int((Self.glide * self.sampleRate).rounded()))
        formatSupported = isFloat
        expectedNext = .nan
    }

    /// Real time. `start`: composition time of the first frame; `discontinuity`: the stream restarted.
    func process(_ list: UnsafeMutablePointer<AudioBufferList>, frameCount: Int, start: Double, discontinuity: Bool) {
        guard formatSupported, frameCount > 0 else { return }
        if os_unfair_lock_trylock(lock) {
            if sharedVersion.pointee != seenVersion {
                seenVersion = sharedVersion.pointee
                for index in 0..<segmentCount { targets[index] = shared[index] }
            }
            os_unfair_lock_unlock(lock)
        }
        var restart = discontinuity || expectedNext.isNaN
        if !restart, start.isFinite, abs(start - expectedNext) > 0.010 { restart = true }
        if restart { active = -1 }
        let origin = start.isFinite ? start : (expectedNext.isNaN ? 0 : expectedNext)
        expectedNext = origin + Double(frameCount) / sampleRate

        let buffers = UnsafeMutableAudioBufferListPointer(list)
        var frame = 0
        while frame < frameCount {
            let t = origin + Double(frame) / sampleRate
            let segment = locate(t)
            let boundary = segment >= 0 ? ends[segment] : nextStart(after: t)
            // Frames before the boundary (a hair of tolerance: a cut on a frame belongs to the next segment).
            let toBoundary = boundary.isFinite ? Int(((boundary - t) * sampleRate - 1e-6).rounded(.up)) : frameCount
            let run = min(frameCount - frame, max(1, toBoundary))
            if segment >= 0 {
                if segment != active {
                    // Another Clip (or a restart): its own level at once, exactly like the committed mix.
                    active = segment
                    gain = targets[segment]
                    glideTarget = gain
                    glideLeft = 0
                }
                apply(buffers, from: frame, count: run, target: targets[segment])
            }
            frame += run
        }
    }

    /// Applies the current gain (gliding toward `target`) to frames `from ..< from + count` of every channel.
    private func apply(_ buffers: UnsafeMutableAudioBufferListPointer, from: Int, count: Int, target: Float) {
        if target != glideTarget {
            glideTarget = target
            glideLeft = glideFrames
            glideStep = (target - gain) / Float(glideFrames)
        }
        var done = 0
        if glideLeft > 0 {
            let ramp = min(count, glideLeft)
            var step = glideStep
            for buffer in buffers {
                guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let channels = max(1, Int(buffer.mNumberChannels))
                guard (from + ramp) * channels <= Int(buffer.mDataByteSize) / MemoryLayout<Float>.size else { continue }
                for channel in 0..<channels {
                    var first = gain
                    let pointer = data + from * channels + channel
                    vDSP_vrampmul(pointer, vDSP_Stride(channels), &first, &step, pointer, vDSP_Stride(channels), vDSP_Length(ramp))
                }
            }
            glideLeft -= ramp
            gain = glideLeft == 0 ? glideTarget : gain + glideStep * Float(ramp)
            done = ramp
        }
        let rest = count - done
        guard rest > 0, gain != 1 else { return }
        var level = gain
        for buffer in buffers {
            guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let channels = max(1, Int(buffer.mNumberChannels))
            guard (from + count) * channels <= Int(buffer.mDataByteSize) / MemoryLayout<Float>.size else { continue }
            for channel in 0..<channels {
                let pointer = data + (from + done) * channels + channel
                vDSP_vsmul(pointer, vDSP_Stride(channels), &level, pointer, vDSP_Stride(channels), vDSP_Length(rest))
            }
        }
    }

    /// The segment containing `t` (moving the cursor), or -1.
    private func locate(_ t: Double) -> Int {
        if cursor >= segmentCount { cursor = segmentCount - 1 }
        while cursor > 0, t < starts[cursor] { cursor -= 1 }
        while cursor < segmentCount - 1, t >= ends[cursor] { cursor += 1 }
        return t >= starts[cursor] && t < ends[cursor] ? cursor : -1
    }

    /// The first segment start after `t` (outside every segment), or infinity.
    private func nextStart(after t: Double) -> Double {
        for index in 0..<segmentCount where starts[index] > t { return starts[index] }
        return .infinity
    }

    #if DEBUG
    /// Tests: runs `process` on interleaved samples.
    func processForTesting(_ samples: inout [Float], channels: Int, start: Double, discontinuity: Bool = false) {
        let frameCount = samples.count / channels
        samples.withUnsafeMutableBytes { bytes in
            var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: UInt32(channels),
                                                                                mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
            process(&list, frameCount: frameCount, start: start, discontinuity: discontinuity)
        }
    }
    #endif
}

// MARK: - Tap

enum LiveGainTap {
    /// A pre-effects tap whose storage retains `processor` until the tap is finalized.
    static func make(_ processor: LiveGainProcessor) -> MTAudioProcessingTap? {
        let client = Unmanaged.passRetained(processor).toOpaque()
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: client,
            init: { _, clientInfo, storageOut in storageOut.pointee = clientInfo },
            finalize: { tap in Unmanaged<LiveGainProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release() },
            prepare: { tap, _, format in
                let processor = Unmanaged<LiveGainProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                let description = format.pointee
                processor.prepare(sampleRate: description.mSampleRate,
                                  isFloat: description.mFormatID == kAudioFormatLinearPCM
                                      && description.mFormatFlags & kAudioFormatFlagIsFloat != 0
                                      && description.mBitsPerChannel == 32)
            },
            unprepare: nil,
            process: { tap, frameCount, _, bufferList, framesOut, flagsOut in
                var range = CMTimeRange()
                guard MTAudioProcessingTapGetSourceAudio(tap, frameCount, bufferList, flagsOut, &range, framesOut) == noErr else { return }
                let processor = Unmanaged<LiveGainProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                let restart = flagsOut.pointee & MTAudioProcessingTapFlags(kMTAudioProcessingTapFlag_StartOfStream) != 0
                processor.process(bufferList, frameCount: Int(framesOut.pointee), start: range.start.seconds, discontinuity: restart)
            })
        var tap: MTAudioProcessingTap?
        guard MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PreEffects, &tap) == noErr,
              let tap else {
            Unmanaged<LiveGainProcessor>.fromOpaque(client).release()
            return nil
        }
        return tap
    }
}
