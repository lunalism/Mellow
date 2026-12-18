#if DEBUG
import AVFoundation
import Darwin
import Foundation
import MediaToolbox
import Synchronization

/// EXPERIMENT (branch `experiment/live-audio-gain`, DEBUG only): isolating the audible distortion heard on iPhone 12
/// while a Sound slider moves during playback with background music (ADR-057 live mix), and prototyping Option A —
/// persistent audio processing taps with smooth real-time gain instead of replacing `AVPlayerItem.audioMix` every 40 ms.
///
/// Selected per launch with `-audioLiveMode <mode>`; without it the app behaves exactly as `baseline` (the shipped
/// path). Any mode also writes `tmp/audio-live-trace.jsonl` (privacy: no file names, paths, media or identifiers).
enum LiveAudioMode: String, CaseIterable, Sendable {
    /// The shipped path: every live level change replaces the item's audio mix (at most every 40 ms).
    case baseline
    /// Sliders move and the draft changes, but no audio mix is ever applied after the composition loads.
    case uiOnly
    /// Same cadence as `baseline`, but every replacement is a NEWLY CONSTRUCTED mix of the levels the composition
    /// loaded with: identical effective gain, only the replacement itself.
    case identicalMix
    /// No slider: while playing, the music volume follows a 20 %↔80 % triangle (2 s period), applied by replacing the
    /// mix every 40 ms with the new constant level (a stepped change).
    case steppedAuto
    /// As `steppedAuto`, but each replacement ramps from the previous level to the new one over `smoothReplacement`
    /// seconds starting at the player's current time (smooth gain, still a replacement).
    case smoothAuto
    /// Option A: one static mix with persistent taps, installed once per composition; levels go to the taps, which
    /// glide to them (`LiveGainProcessor.smoothing`). No replacement while a slider moves.
    case tap

    static let current: LiveAudioMode = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-audioLiveMode"), index + 1 < arguments.count else { return .baseline }
        return LiveAudioMode(rawValue: arguments[index + 1]) ?? .baseline
    }()

    static let isTracing = ProcessInfo.processInfo.arguments.contains("-audioLiveMode")

    /// Transition length of `smoothAuto` replacements (wider than 40 ms because the player renders audio ahead of
    /// its current time; see the trace's `aheadMs` from the tap mode).
    static let smoothReplacement = 0.08
    /// `steppedAuto` / `smoothAuto`: the music volume at `elapsed` seconds of playback (triangle 20…80 %, 2 s period).
    static func autoMusicVolume(elapsed: Double) -> Int {
        let phase = elapsed.truncatingRemainder(dividingBy: 2) / 2
        let tri = phase < 0.5 ? phase * 2 : (1 - phase) * 2
        return Int((20 + 60 * tri).rounded())
    }
}

// MARK: - Real-time gain processor

/// Smooth per-segment gain applied inside an audio tap. The Main Actor writes absolute targets (never ratios to a
/// committed value, so a committed 0 can still be raised); the audio thread picks them up with a try-lock (never
/// blocks: a busy lock keeps the previous targets for one buffer) and glides toward them with a one-pole smoother.
///
/// Segments are composition-time spans (the Clips of the original-sound track; one whole-timeline segment for a music
/// layer). Crossing into another segment, or any discontinuity (seek, start of stream), lands on that segment's target
/// at once — exactly the committed mix's constant-per-Clip steps; smoothing applies only to changes of a target.
///
/// Real-time rules in `process`: no allocation, no Swift collections, no ARC traffic on the hot path, no blocking
/// lock, no logging; statistics are relaxed atomics read by the Main-Actor trace.
final class LiveGainProcessor: @unchecked Sendable {
    /// Time constant of the glide (≈ 63 % of a change after this long; ~99 % after 5×).
    static let smoothing = 0.015

    let segmentCount: Int
    private let starts: UnsafeMutableBufferPointer<Double>
    private let ends: UnsafeMutableBufferPointer<Double>
    private let shared: UnsafeMutableBufferPointer<Float>
    private let sharedVersion: UnsafeMutablePointer<UInt64>
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    // Audio-thread state.
    private let targets: UnsafeMutableBufferPointer<Float>
    private let current: UnsafeMutableBufferPointer<Float>
    private let gains: UnsafeMutableBufferPointer<Float>
    private var seenVersion: UInt64 = 0
    private var cursor = 0
    private var activeSegment = -1
    private var expectedNext = Double.nan
    private var sampleRate = 48_000.0
    private var coefficient: Float = 0
    private var formatSupported = true

    // Statistics (relaxed; read by the trace).
    let callbacks = Atomic<Int>(0)
    let frames = Atomic<Int>(0)
    let discontinuities = Atomic<Int>(0)
    let lockMisses = Atomic<Int>(0)
    let maxGapNanos = Atomic<UInt64>(0)
    let maxProcessNanos = Atomic<UInt64>(0)
    let maxJitterMicros = Atomic<Int>(0)
    let lastHost = Atomic<UInt64>(0)
    let lastStartBits = Atomic<UInt64>(Double.nan.bitPattern)
    let lastGainBits = Atomic<UInt32>(Float(1).bitPattern)
    let lastTargetBits = Atomic<UInt32>(Float(1).bitPattern)
    let unsupportedFormat = Atomic<Bool>(false)

    static let frameCapacity = 16_384

    /// `spans`: (start, end) in composition seconds, sorted, non-overlapping. `initial`: one gain per span.
    init(spans: [(Double, Double)], initial: [Float]) {
        precondition(spans.count == initial.count && !spans.isEmpty)
        segmentCount = spans.count
        starts = .allocate(capacity: spans.count)
        ends = .allocate(capacity: spans.count)
        shared = .allocate(capacity: spans.count)
        targets = .allocate(capacity: spans.count)
        current = .allocate(capacity: spans.count)
        gains = .allocate(capacity: Self.frameCapacity)
        sharedVersion = .allocate(capacity: 1)
        sharedVersion.initialize(to: 0)
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        for (index, span) in spans.enumerated() {
            starts[index] = span.0
            ends[index] = span.1
            shared[index] = initial[index]
            targets[index] = initial[index]
            current[index] = initial[index]
        }
        prepare(sampleRate: 48_000, isFloat: true)
    }

    deinit {
        starts.deallocate(); ends.deallocate(); shared.deallocate(); targets.deallocate(); current.deallocate(); gains.deallocate()
        sharedVersion.deallocate()
        lock.deinitialize(count: 1)
        lock.deallocate()
    }

    /// Main Actor (or any non-real-time thread): new absolute targets, one per segment.
    func setTargets(_ values: [Float]) {
        os_unfair_lock_lock(lock)
        for index in 0..<min(values.count, segmentCount) { shared[index] = values[index] }
        sharedVersion.pointee &+= 1
        os_unfair_lock_unlock(lock)
    }

    /// Tap `prepare` (not real-time critical): the processing format.
    func prepare(sampleRate: Double, isFloat: Bool) {
        self.sampleRate = sampleRate > 0 ? sampleRate : 48_000
        coefficient = Float(1 - exp(-1 / (Self.smoothing * self.sampleRate)))
        formatSupported = isFloat
        unsupportedFormat.store(!isFloat, ordering: .relaxed)
        expectedNext = .nan
    }

    /// The real-time path. `start`: composition time of the first frame; `discontinuity`: the stream restarted.
    func process(_ list: UnsafeMutablePointer<AudioBufferList>, frameCount: Int, start: Double, discontinuity: Bool) {
        let began = mach_absolute_time()
        let previousHost = lastHost.exchange(began, ordering: .relaxed)
        if previousHost != 0 {
            let gap = Self.nanos(began &- previousHost)
            if gap > maxGapNanos.load(ordering: .relaxed) { maxGapNanos.store(gap, ordering: .relaxed) }
        }
        callbacks.add(1, ordering: .relaxed)
        frames.add(frameCount, ordering: .relaxed)
        guard formatSupported, frameCount > 0 else { return }

        if os_unfair_lock_trylock(lock) {
            if sharedVersion.pointee != seenVersion {
                seenVersion = sharedVersion.pointee
                for index in 0..<segmentCount { targets[index] = shared[index] }
            }
            os_unfair_lock_unlock(lock)
        } else {
            lockMisses.add(1, ordering: .relaxed)
        }

        var restarted = discontinuity || expectedNext.isNaN
        if !expectedNext.isNaN, start.isFinite {
            let jitter = abs(start - expectedNext)
            if jitter > 0.010 { restarted = true }
            let micros = Int(jitter * 1_000_000)
            if !restarted, micros > maxJitterMicros.load(ordering: .relaxed) { maxJitterMicros.store(micros, ordering: .relaxed) }
        }
        if restarted {
            if !expectedNext.isNaN { discontinuities.add(1, ordering: .relaxed) }
            for index in 0..<segmentCount { current[index] = targets[index] }
            activeSegment = -1
        }
        let origin = start.isFinite ? start : (expectedNext.isNaN ? 0 : expectedNext)
        expectedNext = origin + Double(frameCount) / sampleRate

        let buffers = UnsafeMutableAudioBufferListPointer(list)
        var offset = 0
        while offset < frameCount {
            let count = min(Self.frameCapacity, frameCount - offset)
            computeGains(count: count, origin: origin + Double(offset) / sampleRate)
            for buffer in buffers {
                guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let channels = max(1, Int(buffer.mNumberChannels))
                let samplesInBuffer = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
                for frame in 0..<count {
                    let gain = gains[frame]
                    let base = (offset + frame) * channels
                    guard base + channels <= samplesInBuffer else { break }
                    for channel in 0..<channels { data[base + channel] *= gain }
                }
            }
            offset += count
        }

        lastStartBits.store(origin.bitPattern, ordering: .relaxed)
        let ended = mach_absolute_time()
        let spent = Self.nanos(ended &- began)
        if spent > maxProcessNanos.load(ordering: .relaxed) { maxProcessNanos.store(spent, ordering: .relaxed) }
    }

    private func computeGains(count: Int, origin: Double) {
        let step = 1 / sampleRate
        for frame in 0..<count {
            let t = origin + Double(frame) * step
            let segment = locate(t)
            guard segment >= 0 else {
                gains[frame] = 1
                continue
            }
            if segment != activeSegment {
                // A Clip boundary (or the first frame after a restart): its own level at once, like the committed mix.
                current[segment] = targets[segment]
                activeSegment = segment
            }
            var gain = current[segment]
            gain += (targets[segment] - gain) * coefficient
            current[segment] = gain
            gains[frame] = gain
        }
        if activeSegment >= 0 {
            lastGainBits.store(current[activeSegment].bitPattern, ordering: .relaxed)
            lastTargetBits.store(targets[activeSegment].bitPattern, ordering: .relaxed)
        }
    }

    /// The segment containing `t` (moving the cursor), or -1 outside every segment.
    private func locate(_ t: Double) -> Int {
        guard segmentCount > 0 else { return -1 }
        if cursor >= segmentCount { cursor = segmentCount - 1 }
        while cursor > 0, t < starts[cursor] { cursor -= 1 }
        while cursor < segmentCount - 1, t >= ends[cursor] { cursor += 1 }
        return t >= starts[cursor] && t < ends[cursor] ? cursor : -1
    }

    private static let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()

    private static func nanos(_ ticks: UInt64) -> UInt64 { ticks &* UInt64(timebase.numer) / UInt64(max(timebase.denom, 1)) }

    // MARK: Test access (no tap)

    /// Runs `process` on interleaved samples (tests).
    func processForTesting(_ samples: inout [Float], channels: Int, start: Double, discontinuity: Bool = false) {
        let frameCount = samples.count / channels
        samples.withUnsafeMutableBytes { bytes in
            var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: UInt32(channels),
                                                                                mDataByteSize: UInt32(bytes.count),
                                                                                mData: bytes.baseAddress))
            process(&list, frameCount: frameCount, start: start, discontinuity: discontinuity)
        }
    }
}

// MARK: - Persistent tap

enum LiveAudioTap {
    /// A tap whose storage retains `processor` until the tap is finalized.
    static func make(_ processor: LiveGainProcessor) -> MTAudioProcessingTap? {
        let client = Unmanaged.passRetained(processor).toOpaque()
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: client,
            init: { _, clientInfo, storageOut in storageOut.pointee = clientInfo },
            finalize: { tap in
                Unmanaged<LiveGainProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
            },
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
        let status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PreEffects, &tap)
        guard status == noErr, let tap else {
            Unmanaged<LiveGainProcessor>.fromOpaque(client).release()
            return nil
        }
        return tap
    }
}

// MARK: - Option A rig

/// One composition's Option A audio: a static mix carrying only the fixed timeline envelopes (music fades,
/// repetitions and crossfades at unit gain; the original-sound track unscaled) with a persistent tap per track, and
/// the user levels (Clip gain × headroom, music gain × headroom — absolute, from `ProjectAudioMixPlan`) sent to the
/// taps. Settled, envelope × tap gain equals the committed mix of the same levels (and the future Export).
@MainActor
final class LiveAudioRig {
    let mix: AVAudioMix
    let clipProcessor: LiveGainProcessor?
    let musicProcessors: [LiveGainProcessor]
    private let layout: PreviewAudioLayout

    init?(layout: PreviewAudioLayout, levels: PreviewAudioLevels) {
        self.layout = layout
        let plan = layout.plan(levels: levels)
        var parameters: [AVAudioMixInputParameters] = []
        var clipProcessor: LiveGainProcessor?
        if let clipTrackID = layout.clipTrackID, !layout.segments.isEmpty {
            let processor = LiveGainProcessor(spans: layout.segments.map { ($0.start, $0.start + $0.duration) },
                                              initial: plan.clipSteps.map(\.gain))
            guard let tap = LiveAudioTap.make(processor) else { return nil }
            let clip = AVMutableAudioMixInputParameters()
            clip.trackID = clipTrackID
            clip.audioTapProcessor = tap
            parameters.append(clip)
            clipProcessor = processor
        }
        var musicProcessors: [LiveGainProcessor] = []
        if let timeline = layout.musicTimeline {
            let duration = max(timeline.projectDuration, 0.001)
            let gain = plan.musicGain * plan.headroom
            for (layer, trackID) in layout.musicTrackIDs.enumerated() {
                let processor = LiveGainProcessor(spans: [(0, duration)], initial: [gain])
                guard let tap = LiveAudioTap.make(processor) else { return nil }
                let music = AVMutableAudioMixInputParameters()
                music.trackID = trackID
                music.audioTapProcessor = tap
                let envelope = Self.envelope(timeline: timeline, layer: layer)
                if envelope.isEmpty { music.setVolume(0, at: .zero) }
                for ramp in envelope {
                    let start = CMTime(seconds: ramp.start, preferredTimescale: 48_000), end = CMTime(seconds: ramp.end, preferredTimescale: 48_000)
                    guard CMTimeCompare(end, start) > 0 else { continue }
                    music.setVolumeRamp(fromStartVolume: ramp.from, toEndVolume: ramp.to, timeRange: CMTimeRange(start: start, end: end))
                }
                parameters.append(music)
                musicProcessors.append(processor)
            }
        }
        guard !parameters.isEmpty else { return nil }
        let mix = AVMutableAudioMix()
        mix.inputParameters = parameters
        guard let immutable = mix.copy() as? AVAudioMix else { return nil }
        self.mix = immutable
        self.clipProcessor = clipProcessor
        self.musicProcessors = musicProcessors
    }

    /// The fixed music envelope of `layer` (fades, repetitions, crossfades) at unit gain.
    nonisolated static func envelope(timeline: MusicTimeline, layer: Int) -> [AudioGainRamp] { timeline.ramps(layer: layer, gain: 1) }

    /// The tap gains for `levels`: per Clip (gain × headroom) and for the music (gain × headroom).
    nonisolated static func tapGains(layout: PreviewAudioLayout, levels: PreviewAudioLevels) -> (clips: [Float], music: Float) {
        let plan = layout.plan(levels: levels)
        return (plan.clipSteps.map(\.gain), plan.musicGain * plan.headroom)
    }

    func apply(_ levels: PreviewAudioLevels) {
        let gains = Self.tapGains(layout: layout, levels: levels)
        clipProcessor?.setTargets(gains.clips)
        for processor in musicProcessors { processor.setTargets([gains.music]) }
    }
}

// MARK: - Smooth replacement (`smoothAuto`)

enum LiveAudioSplice {
    /// Linear level of a contiguous ramp list at `t` (0 outside).
    static func level(_ ramps: [AudioGainRamp], at t: Double) -> Float {
        guard let ramp = ramps.first(where: { t >= $0.start && t <= $0.end }) else { return 0 }
        let span = ramp.end - ramp.start
        return span > 0 ? ramp.from + (ramp.to - ramp.from) * Float((t - ramp.start) / span) : ramp.from
    }

    /// `old` until `t`, a linear transition to `new` over `duration`, then `new`.
    static func splice(old: [AudioGainRamp], new: [AudioGainRamp], at t: Double, duration: Double) -> [AudioGainRamp] {
        let end = t + duration
        var result: [AudioGainRamp] = []
        for ramp in old where ramp.start < t {
            if ramp.end <= t { result.append(ramp) } else { result.append(AudioGainRamp(start: ramp.start, end: t, from: ramp.from, to: level(old, at: t))) }
        }
        let projectEnd = max(old.last?.end ?? 0, new.last?.end ?? 0)
        guard t < projectEnd else { return result }
        let transitionEnd = min(end, projectEnd)
        result.append(AudioGainRamp(start: t, end: transitionEnd, from: level(old, at: t), to: level(new, at: transitionEnd)))
        for ramp in new where ramp.end > transitionEnd {
            if ramp.start >= transitionEnd { result.append(ramp) } else {
                result.append(AudioGainRamp(start: transitionEnd, end: ramp.end, from: level(new, at: transitionEnd), to: ramp.to))
            }
        }
        return result
    }

    /// The `smoothAuto` mix: Clip steps of `new`, music spliced from `old` to `new` at `t`.
    static func mix(layout: PreviewAudioLayout, old: PreviewAudioLevels, new: PreviewAudioLevels, at t: Double) -> AVAudioMix? {
        let before = layout.plan(levels: old), after = layout.plan(levels: new)
        let music = (0..<max(before.musicRamps.count, after.musicRamps.count)).map { layer in
            splice(old: layer < before.musicRamps.count ? before.musicRamps[layer] : [],
                   new: layer < after.musicRamps.count ? after.musicRamps[layer] : [], at: t, duration: LiveAudioMode.smoothReplacement)
        }
        return layout.makeMix(clipSteps: after.clipSteps, musicRamps: music)
    }
}

// MARK: - Trace

/// `tmp/audio-live-trace.jsonl`: one JSON object per line. Written only on the Main Actor (never from the audio
/// thread): a 4 Hz sample of replacement counts, tap statistics, CPU, memory and player state, plus events.
@MainActor
enum LiveAudioTrace {
    static var mixReplacements = 0
    static var levelChanges = 0
    private static var handle: FileHandle?
    private static var lines = 0

    static func record(_ event: String, _ fields: [String: Any] = [:]) {
        guard LiveAudioMode.isTracing, lines < 200_000 else { return }
        lines += 1
        var object = fields
        object["event"] = event
        object["mode"] = LiveAudioMode.current.rawValue
        object["host"] = CACurrentMediaTime()
        if handle == nil {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("audio-live-trace.jsonl")
            if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
            handle = try? FileHandle(forWritingTo: url)
            _ = try? handle?.seekToEnd()
        }
        guard let handle else { return }
        let clean = sanitize(object)
        let data = (try? JSONSerialization.data(withJSONObject: clean))
            ?? (try? JSONSerialization.data(withJSONObject: ["event": "encodeError", "of": event, "host": CACurrentMediaTime()]))
        guard let data else { return }
        handle.write(data)
        handle.write(Data([0x0A]))
    }

    /// JSON has no NaN / infinity: such numbers become -1 (nested dictionaries and arrays included).
    private static func sanitize(_ value: Any) -> Any {
        switch value {
        case let number as Double: return number.isFinite ? number : -1
        case let dictionary as [String: Any]: return dictionary.mapValues(sanitize)
        case let array as [Any]: return array.map(sanitize)
        default: return value
        }
    }

    static func cpuSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
    }

    static func footprintMB() -> Double {
        var info = task_vm_info_data_t()
        var size = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &size) }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    static func stats(_ processor: LiveGainProcessor, name: String, playerSeconds: Double) -> [String: Any] {
        let start = Double(bitPattern: processor.lastStartBits.load(ordering: .relaxed))
        return [
            "tap": name,
            "callbacks": processor.callbacks.load(ordering: .relaxed),
            "frames": processor.frames.load(ordering: .relaxed),
            "discontinuities": processor.discontinuities.load(ordering: .relaxed),
            "lockMisses": processor.lockMisses.load(ordering: .relaxed),
            "maxGapMs": Double(processor.maxGapNanos.exchange(0, ordering: .relaxed)) / 1_000_000,
            "maxProcessMs": Double(processor.maxProcessNanos.exchange(0, ordering: .relaxed)) / 1_000_000,
            "maxJitterUs": processor.maxJitterMicros.exchange(0, ordering: .relaxed),
            "aheadMs": start.isFinite ? (start - playerSeconds) * 1000 : -1,
            "gain": Double(Float(bitPattern: processor.lastGainBits.load(ordering: .relaxed))),
            "target": Double(Float(bitPattern: processor.lastTargetBits.load(ordering: .relaxed))),
            "unsupported": processor.unsupportedFormat.load(ordering: .relaxed),
        ]
    }
}

/// The 4 Hz sampler (one per preview controller while tracing).
@MainActor
final class LiveAudioSampler {
    private var task: Task<Void, Never>?
    private var statusObservation: NSKeyValueObservation?
    private var waits = 0
    private var lastCPU = LiveAudioTrace.cpuSeconds()
    private var lastWall = CACurrentMediaTime()

    init(player: AVPlayer?, rig: @escaping @MainActor () -> LiveAudioRig?) {
        statusObservation = player?.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if player.timeControlStatus == .waitingToPlayAtSpecifiedRate {
                    self.waits += 1
                    LiveAudioTrace.record("waiting", ["reason": player.reasonForWaitingToPlay?.rawValue ?? "none"])
                }
            }
        }
        LiveAudioTrace.record("launch", ["smoothing": LiveGainProcessor.smoothing, "replacementInterval": 0.04,
                                         "pid": Int(ProcessInfo.processInfo.processIdentifier)])
        task = Task { @MainActor [weak self, weak player] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self else {
                    LiveAudioTrace.record("samplerReleased")
                    return
                }
                let cpu = LiveAudioTrace.cpuSeconds(), wall = CACurrentMediaTime()
                let percent = wall > self.lastWall ? (cpu - self.lastCPU) / (wall - self.lastWall) * 100 : 0
                self.lastCPU = cpu
                self.lastWall = wall
                let seconds = player?.currentTime().seconds ?? 0
                var fields: [String: Any] = [
                    "replacements": LiveAudioTrace.mixReplacements, "levelChanges": LiveAudioTrace.levelChanges,
                    "cpuPercent": percent, "memMB": LiveAudioTrace.footprintMB(), "waits": self.waits,
                    "playing": player?.timeControlStatus == .playing, "time": seconds,
                ]
                if let rig = rig() {
                    var taps: [[String: Any]] = []
                    if let clip = rig.clipProcessor { taps.append(LiveAudioTrace.stats(clip, name: "clip", playerSeconds: seconds)) }
                    for (index, music) in rig.musicProcessors.enumerated() {
                        taps.append(LiveAudioTrace.stats(music, name: "music\(index)", playerSeconds: seconds))
                    }
                    fields["taps"] = taps
                }
                LiveAudioTrace.record("sample", fields)
            }
        }
    }

    /// The samplers alive in this process (never released while tracing).
    static var all: [LiveAudioSampler] = []

    func stop() {
        task?.cancel()
        statusObservation = nil
    }
}
#endif
