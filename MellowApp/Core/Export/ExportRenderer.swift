import AVFoundation
import Foundation

/// Typed render failures (no framework strings; details go to the development log only).
enum ExportRenderError: Error, Equatable, Sendable {
    case setupFailed
    case readFailed
    case writeFailed
    /// The volume ran out of space while writing (ROADMAP Phase 9 Task 27).
    case storageFull
    /// The finished file is not the approved output (tracks, raster, duration).
    case outputInvalid
}

/// One render of a built composition to an MP4 (ADR-060 render path): `AVAssetReader` with a video-composition output
/// (the shared `VideoCompositionBuilder` composition) and an audio-mix output (the shared `PreviewAudioLayout`
/// mix of the committed levels) → C1 caption overlay per frame → `AVAssetWriter` with the `ExportProfile` settings.
/// Audio gaps (no Clip sound and no music) and a Project with no audible audio at all become silent AAC of the same
/// length, so every output has one video and one audio track.
///
/// Isolation follows the Working Media normalizer: reader outputs and writer inputs are touched only on their stream's
/// serial queue while samples flow; the reader and writer are started, ended, finished and cancelled only by the
/// owning task, after every stream queue has been quiesced. The lock guards the terminal state only.
/// The caller owns the output's directory and removes it on any failure or cancellation (it may hold a partial file
/// and `.sb-*` sidecars).
final class ExportRenderRun: @unchecked Sendable {
    private let built: BuiltPreviewComposition
    private let audioMix: AVAudioMix?
    private let overlays: [UUID: ExportCaptionOverlay]
    private let outputURL: URL
    private let progress: (@Sendable (Double) -> Void)?

    private let lock = NSLock()
    private var cancelled = false
    private var pumps: [StreamPump] = []

    init(built: BuiltPreviewComposition, audioMix: AVAudioMix?, overlays: [UUID: ExportCaptionOverlay], outputURL: URL,
         progress: (@Sendable (Double) -> Void)?) {
        self.built = built
        self.audioMix = audioMix
        self.overlays = overlays
        self.outputURL = outputURL
        self.progress = progress
    }

    /// Throws `CancellationError` when cancelled, otherwise `ExportRenderError`.
    func run() async throws {
        try await withTaskCancellationHandler {
            try await render()
        } onCancel: {
            cancel()
        }
    }

    func cancel() {
        let current = lock.withLock { () -> [StreamPump] in
            cancelled = true
            return pumps
        }
        for pump in current { pump.resolve(.stopped) }
    }

    private var isCancelled: Bool { lock.withLock { cancelled } }

    private func render() async throws {
        let asset = built.asset
        let duration = built.timeline.duration
        guard duration > .zero else { throw ExportRenderError.setupFailed }
        let videoTracks: [AVAssetTrack], audioTracks: [AVAssetTrack]
        do {
            videoTracks = try await asset.loadTracks(withMediaType: .video)
            audioTracks = try await asset.loadTracks(withMediaType: .audio)
        } catch {
            throw ExportRenderError.setupFailed
        }
        guard !videoTracks.isEmpty else { throw ExportRenderError.setupFailed }
        if isCancelled || Task.isCancelled { throw CancellationError() }

        let reader: AVAssetReader
        let writer: AVAssetWriter
        do {
            reader = try AVAssetReader(asset: asset)
            writer = try AVAssetWriter(outputURL: outputURL, fileType: ExportProfile.fileType)
        } catch {
            Self.log("setup", error)
            throw ExportRenderError.setupFailed
        }
        reader.timeRange = CMTimeRange(start: .zero, duration: duration)
        let videoOutput = AVAssetReaderVideoCompositionOutput(videoTracks: videoTracks, videoSettings: ExportProfile.readerVideoSettings)
        videoOutput.videoComposition = built.videoComposition
        videoOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(videoOutput) else { throw ExportRenderError.setupFailed }
        reader.add(videoOutput)
        var audioOutput: AVAssetReaderAudioMixOutput?
        if !audioTracks.isEmpty {
            let output = AVAssetReaderAudioMixOutput(audioTracks: audioTracks, audioSettings: ExportProfile.readerAudioSettings)
            output.audioMix = audioMix
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else { throw ExportRenderError.setupFailed }
            reader.add(output)
            audioOutput = output
        }

        writer.shouldOptimizeForNetworkUse = ExportProfile.optimizesForNetworkUse
        // No location, device or software metadata (owner-approved 2026-12-21). The container's own creation time
        // (`mvhd` / `creation_time`) is still written by AVFoundation and cannot be removed here.
        writer.metadata = []
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: ExportProfile.videoOutputSettings)
        videoInput.expectsMediaDataInRealTime = false
        videoInput.mediaTimeScale = ExportProfile.videoMediaTimeScale
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: videoInput, sourcePixelBufferAttributes: nil)
        let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: ExportProfile.audioOutputSettings)
        audioInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(videoInput), writer.canAdd(audioInput) else { throw ExportRenderError.setupFailed }
        writer.add(videoInput)
        writer.add(audioInput)

        guard reader.startReading() else {
            Self.log("reader start", reader.error)
            throw ExportRenderError.readFailed
        }
        guard writer.startWriting() else {
            Self.log("writer start", writer.error)
            reader.cancelReading()
            throw Self.classify(writer.error)
        }
        writer.startSession(atSourceTime: .zero)

        let video = VideoProducer(output: videoOutput, adaptor: adaptor, reader: reader, timeline: built.timeline,
                                  overlays: overlays, duration: duration, progress: progress)
        let audio = AudioProducer(output: audioOutput, input: audioInput, reader: reader, duration: duration)
        let videoPump = StreamPump(input: videoInput, label: "video", step: video.step)
        let audioPump = StreamPump(input: audioInput, label: "audio", step: audio.step)
        let alreadyCancelled = lock.withLock { () -> Bool in
            pumps = [videoPump, audioPump]
            return cancelled
        }
        if alreadyCancelled { videoPump.resolve(.stopped); audioPump.resolve(.stopped) }

        async let videoOutcome = videoPump.run()
        async let audioOutcome = audioPump.run()
        let outcomes = await (videoOutcome, audioOutcome)
        await videoPump.quiesce()
        await audioPump.quiesce()

        func abort() {
            reader.cancelReading()
            if writer.status == .writing { writer.cancelWriting() }
        }
        if isCancelled || Task.isCancelled || outcomes.0 == .stopped || outcomes.1 == .stopped {
            abort()
            throw CancellationError()
        }
        if case .failed(let failure) = outcomes.0 {
            let error = failure == .writeFailed ? Self.classify(writer.error) : failure
            Self.log("video stream", writer.error ?? reader.error)
            abort()
            throw error
        }
        if case .failed(let failure) = outcomes.1 {
            let error = failure == .writeFailed ? Self.classify(writer.error) : failure
            Self.log("audio stream", writer.error ?? reader.error)
            abort()
            throw error
        }
        guard reader.status == .completed else {
            Self.log("reader", reader.error)
            abort()
            throw ExportRenderError.readFailed
        }
        writer.endSession(atSourceTime: duration)
        await writer.finishWriting()
        guard writer.status == .completed else {
            Self.log("finish", writer.error)
            throw Self.classify(writer.error)
        }
        if isCancelled || Task.isCancelled { throw CancellationError() }
    }

    /// An out-of-space failure anywhere in the error chain is `storageFull`; anything else is `writeFailed`.
    static func classify(_ error: Error?) -> ExportRenderError {
        var current = error as NSError?
        while let error = current {
            if (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
                || (error.domain == NSPOSIXErrorDomain && error.code == Int(ENOSPC))
                || (error.domain == AVFoundationErrorDomain && error.code == AVError.Code.diskFull.rawValue) {
                return .storageFull
            }
            current = error.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return .writeFailed
    }

    private static func log(_ stage: StaticString, _ error: Error?) {
        let ns = error as NSError?
        MellowLog.app.error("Export render \(stage, privacy: .public) failed domain=\(ns?.domain ?? "-", privacy: .public) code=\(ns?.code ?? 0, privacy: .public)")
    }
}

// MARK: - Streams

private enum StreamStep {
    case appended
    case finished
    case failed(ExportRenderError)
}

private enum StreamOutcome: Equatable {
    case finished
    case failed(ExportRenderError)
    case stopped
}

/// Feeds one writer input on its own serial queue through `requestMediaDataWhenReady`; resolves exactly once.
private final class StreamPump: @unchecked Sendable {
    private let input: AVAssetWriterInput
    private let queue: DispatchQueue
    private let step: () -> StreamStep
    private let lock = NSLock()
    private var outcome: StreamOutcome?
    private var continuation: CheckedContinuation<StreamOutcome, Never>?

    init(input: AVAssetWriterInput, label: String, step: @escaping () -> StreamStep) {
        self.input = input
        self.step = step
        queue = DispatchQueue(label: "com.mellow.export.\(label)", qos: .userInitiated)
    }

    private var isResolved: Bool { lock.withLock { outcome != nil } }

    func run() async -> StreamOutcome {
        await withCheckedContinuation { continuation in
            let resolved = lock.withLock { () -> StreamOutcome? in
                if let outcome { return outcome }
                self.continuation = continuation
                return nil
            }
            if let resolved {
                continuation.resume(returning: resolved)
                return
            }
            input.requestMediaDataWhenReady(on: queue) { [self] in drain() }
        }
    }

    private func drain() {
        while !isResolved && input.isReadyForMoreMediaData {
            switch step() {
            case .appended: continue
            case .finished: resolve(.finished); return
            case .failed(let error): resolve(.failed(error)); return
            }
        }
    }

    func resolve(_ value: StreamOutcome) {
        let waiter = lock.withLock { () -> CheckedContinuation<StreamOutcome, Never>? in
            guard outcome == nil else { return nil }
            outcome = value
            defer { continuation = nil }
            return continuation
        }
        waiter?.resume(returning: value)
    }

    /// Returns after any drain already running on this queue has returned.
    func quiesce() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { continuation.resume() }
        }
    }
}

/// Video: exactly one frame per 1/30 s tick for the whole duration (ADR-060: fixed 30 fps on the 1/30 grid, no dropped or
/// duplicate timestamps). The video-composition output can deliver fewer frames than ticks where a source is slower than
/// 30 fps (iPhone 14 Pro device run 2026-12-21: a 24 fps Clip lost one tick in five); a tick without a delivered frame
/// repeats the previous frame at that tick's timestamp. A delivered frame is placed on the tick its time rounds to; a
/// second frame for a tick already written is dropped. Each Clip's caption overlay is composited once into each
/// delivered frame (`PreviewTimeline.clipID(at:)` boundary rule), so a repeated frame carries its caption with it.
/// Queue-confined.
private final class VideoProducer {
    private let output: AVAssetReaderOutput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let reader: AVAssetReader
    private let timeline: PreviewTimeline
    private let overlays: [UUID: ExportCaptionOverlay]
    private let durationSeconds: Double
    private let progress: (@Sendable (Double) -> Void)?
    private var lastReported = -1.0
    /// Ticks `0 ..< tickCount` are written: every `k / 30` strictly inside the duration.
    private let tickCount: Int64
    private var nextTick: Int64 = 0
    /// A delivered frame (caption composited) waiting for its tick.
    private var pending: (pixels: CVPixelBuffer, tick: Int64)?
    /// The last frame written, repeated for ticks without a delivered frame.
    private var previous: CVPixelBuffer?
    private var readerExhausted = false

    init(output: AVAssetReaderOutput, adaptor: AVAssetWriterInputPixelBufferAdaptor, reader: AVAssetReader, timeline: PreviewTimeline,
         overlays: [UUID: ExportCaptionOverlay], duration: CMTime, progress: (@Sendable (Double) -> Void)?) {
        self.output = output
        self.adaptor = adaptor
        self.reader = reader
        self.timeline = timeline
        self.overlays = overlays
        self.durationSeconds = max(duration.seconds, 0.001)
        self.progress = progress
        tickCount = Self.tickCount(for: duration)
    }

    /// The number of 1/30 ticks `k / 30` with `k / 30 < duration` (exact rational arithmetic).
    static func tickCount(for duration: CMTime) -> Int64 {
        guard duration.isNumeric, duration > .zero else { return 0 }
        let scaled = duration.convertScale(ExportProfile.videoMediaTimeScale, method: .roundHalfAwayFromZero).value
        let perTick = Int64(ExportProfile.videoMediaTimeScale) / Int64(ExportProfile.framesPerSecond)
        return (scaled + perTick - 1) / perTick
    }

    func step() -> StreamStep {
        if nextTick >= tickCount {
            // Drain what the reader still holds (at most a frame at or past the end) so it completes.
            while !readerExhausted, output.copyNextSampleBuffer() != nil {}
            if reader.status == .failed || reader.status == .cancelled { return .failed(.readFailed) }
            readerExhausted = true
            adaptor.assetWriterInput.markAsFinished()
            return .finished
        }
        if pending == nil, !readerExhausted {
            if let failure = pull() { return failure }
            if pending == nil, !readerExhausted { return .appended }   // a sample without a usable frame; try again
        }
        let pixels: CVPixelBuffer
        if let pending, pending.tick <= nextTick {
            // Its own tick (or the very first ticks, before any frame was delivered).
            pixels = pending.pixels
            if pending.tick == nextTick { self.pending = nil }
        } else if let previous {
            pixels = previous
        } else if let pending {
            pixels = pending.pixels
        } else {
            // Nothing was ever delivered for the remaining ticks: not the approved output.
            return .failed(.readFailed)
        }
        let time = CMTime(value: nextTick, timescale: ExportProfile.framesPerSecond)
        guard adaptor.append(pixels, withPresentationTime: time) else { return .failed(.writeFailed) }
        previous = pixels
        nextTick += 1
        let fraction = min(1, max(0, time.seconds / durationSeconds))
        if fraction - lastReported >= 0.01 {
            lastReported = fraction
            progress?(fraction)
        }
        return .appended
    }

    /// Reads the next delivered frame into `pending`, or marks the reader exhausted. Frames for ticks already written
    /// or beyond the duration are dropped.
    private func pull() -> StreamStep? {
        guard let sample = output.copyNextSampleBuffer() else {
            if reader.status == .failed || reader.status == .cancelled { return .failed(.readFailed) }
            readerExhausted = true
            return nil
        }
        guard let pixels = CMSampleBufferGetImageBuffer(sample) else { return nil }
        let time = CMSampleBufferGetPresentationTimeStamp(sample)
        guard time.isNumeric else { return nil }
        let tick = Int64((time.seconds * Double(ExportProfile.framesPerSecond)).rounded())
        guard tick >= nextTick, tick < tickCount else { return nil }
        if let clipID = timeline.clipID(at: CMTime(value: tick, timescale: ExportProfile.framesPerSecond)), let overlay = overlays[clipID] {
            guard overlay.composite(onto: pixels) else { return .failed(.setupFailed) }
        }
        pending = (pixels, tick)
        return nil
    }
}

/// Audio: the mixed composition audio with every gap — before, between and after the mixed audio, or the whole
/// Project when it has no audio track — filled with silence, so the AAC track covers exactly the video's length.
/// Queue-confined.
private final class AudioProducer {
    private static let sampleRate = Int64(ExportProfile.audioSampleRate)
    private static let silenceChunk: Int64 = 4_800
    /// Gaps up to this many samples are rounding, not missing audio.
    private static let gapTolerance: Int64 = 2

    private let output: AVAssetReaderOutput?
    private let input: AVAssetWriterInput
    private let reader: AVAssetReader
    private let totalFrames: Int64
    private var cursor: Int64 = 0
    private var pending: CMSampleBuffer?
    private var exhausted: Bool
    private var format: CMAudioFormatDescription?

    init(output: AVAssetReaderOutput?, input: AVAssetWriterInput, reader: AVAssetReader, duration: CMTime) {
        self.output = output
        self.input = input
        self.reader = reader
        exhausted = output == nil
        totalFrames = CMTimeConvertScale(duration, timescale: CMTimeScale(Self.sampleRate), method: .roundHalfAwayFromZero).value
    }

    func step() -> StreamStep {
        if pending == nil, !exhausted, let output {
            if let sample = output.copyNextSampleBuffer() {
                if format == nil { format = CMSampleBufferGetFormatDescription(sample) }
                pending = sample
            } else {
                if reader.status == .failed || reader.status == .cancelled { return .failed(.readFailed) }
                exhausted = true
            }
        }
        if let sample = pending {
            let start = CMTimeConvertScale(CMSampleBufferGetPresentationTimeStamp(sample), timescale: CMTimeScale(Self.sampleRate),
                                           method: .roundHalfAwayFromZero).value
            if start - cursor > Self.gapTolerance {
                return appendSilence(frames: min(start - cursor, Self.silenceChunk))
            }
            pending = nil
            guard input.append(sample) else { return .failed(.writeFailed) }
            cursor = max(cursor, start + Int64(CMSampleBufferGetNumSamples(sample)))
            return .appended
        }
        if exhausted, cursor + Self.gapTolerance < totalFrames {
            return appendSilence(frames: min(totalFrames - cursor, Self.silenceChunk))
        }
        guard exhausted else { return .appended }
        input.markAsFinished()
        return .finished
    }

    private func appendSilence(frames: Int64) -> StreamStep {
        guard let format = format ?? Self.defaultFormat(), let sample = Self.silence(frames: Int(frames), at: cursor, format: format) else {
            return .failed(.setupFailed)
        }
        self.format = format
        guard input.append(sample) else { return .failed(.writeFailed) }
        cursor += frames
        return .appended
    }

    /// Interleaved float32 stereo at 48 kHz: what the audio-mix output delivers.
    static func defaultFormat() -> CMAudioFormatDescription? {
        var asbd = AudioStreamBasicDescription(mSampleRate: Float64(sampleRate), mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
                                               mBytesPerPacket: 8, mFramesPerPacket: 1, mBytesPerFrame: 8, mChannelsPerFrame: 2,
                                               mBitsPerChannel: 32, mReserved: 0)
        var layout = AudioChannelLayout()
        layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
        var description: CMAudioFormatDescription?
        let status = CMAudioFormatDescriptionCreate(allocator: kCFAllocatorDefault, asbd: &asbd, layoutSize: MemoryLayout<AudioChannelLayout>.size,
                                                    layout: &layout, magicCookieSize: 0, magicCookie: nil, extensions: nil,
                                                    formatDescriptionOut: &description)
        return status == noErr ? description : nil
    }

    static func silence(frames: Int, at position: Int64, format: CMAudioFormatDescription) -> CMSampleBuffer? {
        guard frames > 0, let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
              asbd.mFormatID == kAudioFormatLinearPCM, asbd.mBytesPerFrame > 0, asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0 else { return nil }
        let length = frames * Int(asbd.mBytesPerFrame)
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: length,
                                                 blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
                                                 dataLength: length, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == kCMBlockBufferNoErr,
              let block, CMBlockBufferFillDataBytes(with: 0, blockBuffer: block, offsetIntoDestination: 0, dataLength: length) == kCMBlockBufferNoErr
        else { return nil }
        var sample: CMSampleBuffer?
        let status = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: frames,
            presentationTimeStamp: CMTime(value: position, timescale: CMTimeScale(sampleRate)), packetDescriptions: nil, sampleBufferOut: &sample)
        return status == noErr ? sample : nil
    }
}

// MARK: - Output validation

/// Successful render = the writer completed AND the file is the approved shape (ROADMAP Phase 9 Task 9): one H.264
/// 1080 × 1920 video track, one AAC track, and the composition's length within one frame.
enum ExportOutputValidator {
    static func validate(_ url: URL, expectedDuration: CMTime) async throws {
        let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        do {
            let videos = try await asset.loadTracks(withMediaType: .video)
            let audios = try await asset.loadTracks(withMediaType: .audio)
            guard videos.count == 1, audios.count == 1 else { throw ExportRenderError.outputInvalid }
            let (size, videoFormats) = try await videos[0].load(.naturalSize, .formatDescriptions)
            let audioFormats = try await audios[0].load(.formatDescriptions)
            guard Int(size.width.rounded()) == ExportProfile.width, Int(size.height.rounded()) == ExportProfile.height,
                  videoFormats.first.map(CMFormatDescriptionGetMediaSubType) == kCMVideoCodecType_H264,
                  audioFormats.first.map(CMFormatDescriptionGetMediaSubType) == kAudioFormatMPEG4AAC else {
                throw ExportRenderError.outputInvalid
            }
            let duration = try await asset.load(.duration)
            let difference = abs(duration.seconds - expectedDuration.seconds)
            guard duration.isNumeric, difference <= ExportProfile.frameDuration.seconds + 0.001 else { throw ExportRenderError.outputInvalid }
        } catch let error as ExportRenderError {
            throw error
        } catch {
            throw ExportRenderError.outputInvalid
        }
    }
}
