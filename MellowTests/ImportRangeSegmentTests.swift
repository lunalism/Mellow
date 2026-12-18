import AVFoundation
import CoreMedia
import VideoToolbox
import XCTest
@testable import Mellow

/// ADR-058 range import, end to end on real files: fixtures carry a frame number in every frame (12 binary blocks) and
/// short audio cues at known times. Each test cuts a range through the real inspect → classify → range → plan →
/// normalize path and decodes the OUTPUT (frames and samples), so it checks what is actually in the file — not
/// only its duration metadata.
final class ImportRangeSegmentTests: XCTestCase {
    private var root: URL!
    private let inspector = AVAssetImportSourceInspector()

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("RangeSegment-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    // MARK: - Fixtures

    enum Audio: Equatable { case none, lpcm, aac }
    enum Video: Equatable { case h264, hevc, hevcHLG }

    struct Fixture {
        var width = 540, height = 960
        var video: Video = .h264
        var transform: CGAffineTransform = .identity
        /// Presentation time of every frame (seconds as exact rationals over `timescale`).
        var frameTimes: [CMTime]
        var end: CMTime
        var audio: Audio = .lpcm
        var cues: [Double] = []

        static func constant(fps: Int32, seconds: Double, audio: Audio = .lpcm, cueEvery: Double = 0.5, firstCue: Double = 0.25) -> Fixture {
            let count = Int((seconds * Double(fps)).rounded())
            let times = (0..<count).map { CMTime(value: CMTimeValue($0), timescale: fps) }
            let cues = audio == .none ? [] : stride(from: firstCue, to: seconds - 0.02, by: cueEvery).map { $0 }
            return Fixture(frameTimes: times, end: CMTime(value: CMTimeValue(count), timescale: fps), audio: audio, cues: cues)
        }
    }

    static let bits = 12
    static let cueLength = 0.010
    static let cueRate = 48_000

    private func write(_ f: Fixture) async throws -> URL {
        let url = root.appendingPathComponent("source-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        var settings: [String: Any] = [AVVideoWidthKey: f.width, AVVideoHeightKey: f.height]
        let pixelFormat: OSType
        switch f.video {
        case .h264, .hevc:
            settings[AVVideoCodecKey] = f.video == .h264 ? AVVideoCodecType.h264 : AVVideoCodecType.hevc
            settings[AVVideoColorPropertiesKey] = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                                   AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                                   AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]
            // Long GOP so most cuts land on non-keyframes.
            settings[AVVideoCompressionPropertiesKey] = [AVVideoMaxKeyFrameIntervalKey: 90, AVVideoAllowFrameReorderingKey: true]
            pixelFormat = kCVPixelFormatType_32BGRA
        case .hevcHLG:
            settings[AVVideoCodecKey] = AVVideoCodecType.hevc
            settings[AVVideoColorPropertiesKey] = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_2020,
                                                   AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_2100_HLG,
                                                   AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_2020]
            settings[AVVideoCompressionPropertiesKey] = [AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String,
                                                         AVVideoMaxKeyFrameIntervalKey: 90]
            pixelFormat = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        input.transform = f.transform
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: pixelFormat, kCVPixelBufferWidthKey as String: f.width, kCVPixelBufferHeightKey as String: f.height])
        writer.add(input)
        var audioInput: AVAssetWriterInput?
        if f.audio != .none {
            var audioSettings: [String: Any] = [AVSampleRateKey: Self.cueRate, AVNumberOfChannelsKey: 1,
                                                AVChannelLayoutKey: AVFoundationWorkingMediaNormalizer.channelLayoutData(kAudioChannelLayoutTag_Mono)]
            if f.audio == .aac {
                audioSettings[AVFormatIDKey] = kAudioFormatMPEG4AAC
                audioSettings[AVEncoderBitRateKey] = 96_000
            } else {
                audioSettings[AVFormatIDKey] = kAudioFormatLinearPCM
                audioSettings[AVLinearPCMBitDepthKey] = 16
                audioSettings[AVLinearPCMIsFloatKey] = false
                audioSettings[AVLinearPCMIsBigEndianKey] = false
                audioSettings[AVLinearPCMIsNonInterleaved] = false
            }
            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            a.expectsMediaDataInRealTime = false
            writer.add(a)
            audioInput = a
        }
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        // Each input pulls its own samples when it is ready (two independent queues): a hand-interleaved loop can
        // deadlock when both inputs report not-ready while each waits for the other to advance.
        let pump = FixturePump(fixture: f, video: input, adaptor: adaptor, audio: audioInput,
                               audioFrames: Int(f.end.seconds * Double(Self.cueRate)))
        try await pump.run()
        writer.endSession(atSourceTime: f.end)
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        return url
    }

    /// Mid-grey frame; the top band holds the frame index as 12 binary blocks (white = 1), most significant first.
    fileprivate static func paint(_ buffer: CVPixelBuffer, index: Int, width: Int, height: Int) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let band = height / 12, block = width / bits
        func bit(_ column: Int) -> Bool {
            let position = column / block
            guard position < bits else { return false }
            return (index >> (bits - 1 - position)) & 1 == 1
        }
        if CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA {
            let base = CVPixelBufferGetBaseAddress(buffer)!, stride = CVPixelBufferGetBytesPerRow(buffer)
            // One code row, copied into every band row; the rest is a flat grey.
            var codeRow = [UInt8](repeating: 255, count: width * 4)
            for column in 0..<width {
                let value: UInt8 = bit(column) ? 235 : 20
                codeRow[column * 4] = value; codeRow[column * 4 + 1] = value; codeRow[column * 4 + 2] = value
            }
            for row in 0..<height {
                let line = base.advanced(by: row * stride)
                if row < band { codeRow.withUnsafeBytes { _ = memcpy(line, $0.baseAddress!, width * 4) } } else { memset(line, 110, width * 4) }
            }
        } else {
            let luma = CVPixelBufferGetBaseAddressOfPlane(buffer, 0)!, lumaStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
            for row in 0..<height {
                let line = luma.advanced(by: row * lumaStride).assumingMemoryBound(to: UInt16.self)
                for column in 0..<width {
                    let value: UInt16 = row < band ? (bit(column) ? 900 : 80) : 400
                    line[column] = value << 6
                }
            }
            let chroma = CVPixelBufferGetBaseAddressOfPlane(buffer, 1)!, chromaStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
            for row in 0..<CVPixelBufferGetHeightOfPlane(buffer, 1) {
                let line = chroma.advanced(by: row * chromaStride).assumingMemoryBound(to: UInt16.self)
                for i in 0..<(CVPixelBufferGetWidthOfPlane(buffer, 1) * 2) { line[i] = 512 << 6 }
            }
        }
    }

    /// Mono 16-bit PCM: silence with a 1 kHz burst (0.5 full scale) of `cueLength` at every cue time.
    fileprivate static func pcm(startFrame: Int, frames: Int, cues: [Double]) throws -> CMSampleBuffer {
        var asbd = AudioStreamBasicDescription(mSampleRate: Float64(cueRate), mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2,
                                               mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
        var format: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil,
                                       extensions: nil, formatDescriptionOut: &format)
        var samples = [Int16](repeating: 0, count: frames)
        let cueFrames = Int(cueLength * Double(cueRate))
        for cue in cues {
            let first = Int((cue * Double(cueRate)).rounded())
            for n in 0..<cueFrames {
                let absolute = first + n, local = absolute - startFrame
                guard local >= 0, local < frames else { continue }
                samples[local] = Int16(0.5 * 32_767 * sin(2 * Double.pi * 1_000 * Double(n) / Double(cueRate)))
            }
        }
        let length = frames * 2
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: length, blockAllocator: nil, customBlockSource: nil,
                                           offsetToData: 0, dataLength: length, flags: 0, blockBufferOut: &block)
        samples.withUnsafeBytes { raw in _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block!, offsetIntoDestination: 0, dataLength: length) }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(cueRate)),
                                        presentationTimeStamp: CMTime(value: CMTimeValue(startFrame), timescale: CMTimeScale(cueRate)), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: format,
                             sampleCount: frames, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil,
                             sampleBufferOut: &sample)
        return try XCTUnwrap(sample)
    }

    // MARK: - Output decoding

    struct DecodedFrame { let time: CMTime; let index: Int? }

    /// Every output video frame with its decoded frame number (nil when the code is unreadable).
    private func decodedFrames(_ url: URL, transform: CGAffineTransform = .identity, natural: (Int, Int) = (540, 960)) async throws -> [DecodedFrame] {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        // Block centres in the natural raster, mapped through the source transform into the presentation raster.
        let presentation = CGRect(x: 0, y: 0, width: natural.0, height: natural.1).applying(transform).standardized
        let band = Double(natural.1) / 12, block = Double(natural.0) / Double(Self.bits)
        let centres: [CGPoint] = (0..<Self.bits).map { position in
            let p = CGPoint(x: (Double(position) + 0.5) * block, y: band / 2).applying(transform)
            return CGPoint(x: (p.x - presentation.minX) / presentation.width, y: (p.y - presentation.minY) / presentation.height)
        }
        var frames: [DecodedFrame] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let image = CMSampleBufferGetImageBuffer(sample) else { continue }
            CVPixelBufferLockBaseAddress(image, .readOnly)
            let base = CVPixelBufferGetBaseAddress(image)!, stride = CVPixelBufferGetBytesPerRow(image)
            let w = CVPixelBufferGetWidth(image), h = CVPixelBufferGetHeight(image)
            var value = 0, readable = true
            for centre in centres {
                let x = min(w - 1, Int(centre.x * Double(w))), y = min(h - 1, Int(centre.y * Double(h)))
                let pixel = base.advanced(by: y * stride + x * 4).assumingMemoryBound(to: UInt8.self)
                let luma = (Int(pixel[0]) + Int(pixel[1]) + Int(pixel[2])) / 3
                if luma > 90, luma < 160 { readable = false }
                value = value << 1 | (luma >= 128 ? 1 : 0)
            }
            CVPixelBufferUnlockBaseAddress(image, .readOnly)
            frames.append(DecodedFrame(time: CMSampleBufferGetPresentationTimeStamp(sample), index: readable ? value : nil))
        }
        XCTAssertEqual(reader.status, .completed)
        return frames
    }

    /// Onset times (seconds) of the output's audio cues, from decoded float PCM.
    private func cueOnsets(_ url: URL) async throws -> (onsets: [Double], duration: Double)? {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else { return nil }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false, AVNumberOfChannelsKey: 1, AVSampleRateKey: Self.cueRate])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var values: [Float] = []
        var firstTime: CMTime?
        while let sample = output.copyNextSampleBuffer() {
            if firstTime == nil { firstTime = CMSampleBufferGetPresentationTimeStamp(sample) }
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let length = CMBlockBufferGetDataLength(block)
            var chunk = [Float](repeating: 0, count: length / 4)
            chunk.withUnsafeMutableBytes { raw in _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: raw.baseAddress!) }
            values.append(contentsOf: chunk)
        }
        let origin = firstTime?.seconds ?? 0
        var onsets: [Double] = []
        var quietUntil = 0
        for (i, v) in values.enumerated() where i >= quietUntil && abs(v) > 0.2 {
            onsets.append(origin + Double(i) / Double(Self.cueRate))
            quietUntil = i + Int(0.1 * Double(Self.cueRate))
        }
        return (onsets, origin + Double(values.count) / Double(Self.cueRate))
    }

    // MARK: - Pipeline

    private func time(_ value: Int64, _ scale: Int32) -> MediaTime { try! MediaTime(value: value, timescale: scale) }

    /// inspect → preflight → range → plan → normalize, as Select Clips / Add / Replace run it.
    private func cut(_ url: URL, start: MediaTime, duration: MediaTime) async throws -> (WorkingMediaNormalizationResult, WorkingMediaNormalizationPlan, ImportAcceptedItem) {
        let outcome = try await ImportSelectionPreflight(inspector: inspector).run([ImportCandidate(url: url)], context: .singleCandidate)
        let pending = try XCTUnwrap(outcome.accepted.first, "long source accepted: \(outcome.excluded.map(\.rejection))")
        XCTAssertTrue(pending.requiresRangeSelection)
        XCTAssertEqual(outcome.rangeSelectionItems.count, 1)
        XCTAssertThrowsError(try WorkingMediaPlanBuilder.plan(for: pending), "no plan before a range is chosen")
        let item = try pending.selecting(try ImportSourceSegment(start: start, duration: duration, within: pending.fullSourceDuration))
        let plan = try WorkingMediaPlanBuilder.plan(for: item)
        let destination = root.appendingPathComponent("out-\(UUID().uuidString).mov")
        let result = try await AVFoundationWorkingMediaNormalizer(inspector: inspector).normalize(sourceURL: url, destinationURL: destination, plan: plan)
        return (result, plan, item)
    }

    /// Every output frame shows the source frame on screen at `start + t` (latest source frame presented at or before).
    private func assertFrames(_ frames: [DecodedFrame], source: Fixture, start: Double, duration: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(frames.isEmpty, file: file, line: line)
        XCTAssertEqual(frames.first?.time.seconds ?? -1, 0, accuracy: 1e-9, "output timeline starts at zero", file: file, line: line)
        for frame in frames {
            let t = start + frame.time.seconds
            let expected = source.frameTimes.lastIndex { $0.seconds <= t + 1e-9 }
            XCTAssertEqual(frame.index, expected, "output \(frame.time.seconds)s ← source \(t)s", file: file, line: line)
        }
        XCTAssertLessThan(frames.last!.time.seconds, duration, file: file, line: line)
    }

    /// Cues inside `[start, start + duration)` appear at `cue − start` (±3 ms); nothing outside leaks in.
    private func assertCues(_ url: URL, source: Fixture, start: Double, duration: Double, file: StaticString = #filePath, line: UInt = #line) async throws {
        let decoded = try await cueOnsets(url)
        let (onsets, length) = try XCTUnwrap(decoded, "audio present", file: file, line: line)
        let expected = source.cues.filter { $0 >= start && $0 + Self.cueLength / 2 < start + duration }.map { $0 - start }
        XCTAssertEqual(onsets.count, expected.count, "cues \(onsets) vs \(expected)", file: file, line: line)
        for (onset, cue) in zip(onsets, expected) { XCTAssertEqual(onset, cue, accuracy: 0.003, file: file, line: line) }
        XCTAssertEqual(length, duration, accuracy: 0.03, "audio ends with the range", file: file, line: line)
    }

    // MARK: - Tests

    func testMiddleRangeOfThirtySecondSourceIsFrameAndSampleExact() async throws {
        // 12.0–17.0 s of a 30 s 30 fps source; a cue sits 30 ms before the start and 30 ms after the end.
        var f = Fixture.constant(fps: 30, seconds: 30)
        f.cues += [11.97, 17.03]
        f.cues.sort()
        let url = try await write(f)
        let (result, plan, item) = try await cut(url, start: .seconds(12), duration: .seconds(5))
        XCTAssertEqual(plan.segmentStart, .seconds(12))
        XCTAssertTrue(plan.sourceDuration.isSameTime(as: .seconds(5)))
        XCTAssertTrue(plan.reasons.contains(.segment))
        XCTAssertTrue(item.sourceDuration.isSameTime(as: .seconds(5)))
        XCTAssertTrue(item.fullSourceDuration.isSameTime(as: .seconds(30)))
        XCTAssertTrue(plan.acceptedOutputDuration.contains(result.outputDuration))
        XCTAssertFalse(result.outputDuration < .seconds(5))
        assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 12, duration: 5)
        try await assertCues(result.destinationURL, source: f, start: 12, duration: 5)
    }

    func testFractionalNonKeyframeCutsAt24And60Fps() async throws {
        for fps: Int32 in [24, 60] {
            let f = Fixture.constant(fps: fps, seconds: 9, cueEvery: 0.37, firstCue: 0.11)
            let url = try await write(f)
            // 3.217 s → 1.3 s long: neither edge is on a frame or a keyframe.
            let start = time(3217, 1000), duration = time(13, 10)
            let (result, plan, _) = try await cut(url, start: start, duration: duration)
            XCTAssertTrue(plan.outputFrameDuration.isSameTime(as: time(1, fps == 24 ? 24 : 30)), "\(fps) fps cadence")
            assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 3.217, duration: 1.3)
            try await assertCues(result.destinationURL, source: f, start: 3.217, duration: 1.3)
        }
    }

    func testFirstAndTerminalRanges() async throws {
        let f = Fixture.constant(fps: 30, seconds: 8)
        let url = try await write(f)
        let (first, _, _) = try await cut(url, start: .zero, duration: .seconds(5))
        assertFrames(try await decodedFrames(first.destinationURL), source: f, start: 0, duration: 5)
        try await assertCues(first.destinationURL, source: f, start: 0, duration: 5)
        // The last 2.5 s, ending exactly at the source end (short terminal frame and audio tail included).
        let (last, _, _) = try await cut(url, start: time(55, 10), duration: time(25, 10))
        assertFrames(try await decodedFrames(last.destinationURL), source: f, start: 5.5, duration: 2.5)
        try await assertCues(last.destinationURL, source: f, start: 5.5, duration: 2.5)
    }

    func testVariableCadenceSourceShowsTheFrameOnScreen() async throws {
        // Irregular frame times (bursts and gaps) over 7 s.
        var times: [CMTime] = []
        var t: Int64 = 0
        var step = 0
        while t < 7 * 600 {
            times.append(CMTime(value: t, timescale: 600))
            t += [20, 20, 35, 10, 50, 20, 15][step % 7]
            step += 1
        }
        let f = Fixture(frameTimes: times, end: CMTime(value: 7 * 600, timescale: 600), audio: .lpcm, cues: [1.1, 2.6, 3.95, 5.2])
        let url = try await write(f)
        let (result, _, _) = try await cut(url, start: time(2333, 1000), duration: time(41, 10))
        assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 2.333, duration: 4.1)
        try await assertCues(result.destinationURL, source: f, start: 2.333, duration: 4.1)
    }

    func testAACSourceRangeIsTranscodedSampleAccurately() async throws {
        let f = Fixture.constant(fps: 30, seconds: 12, audio: .aac, cueEvery: 0.41, firstCue: 0.2)
        let url = try await write(f)
        let (result, plan, _) = try await cut(url, start: time(4321, 1000), duration: time(37, 10))
        guard case .transcode = plan.audio else { return XCTFail("a range of AAC is transcoded, not passed through: \(plan.audio)") }
        assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 4.321, duration: 3.7)
        try await assertCues(result.destinationURL, source: f, start: 4.321, duration: 3.7)
    }

    func testSilentSourceStaysSilent() async throws {
        let f = Fixture.constant(fps: 30, seconds: 7, audio: .none)
        let url = try await write(f)
        let (result, plan, _) = try await cut(url, start: .seconds(1), duration: .seconds(3))
        XCTAssertEqual(plan.audio, .none)
        let audioTracks = try await AVURLAsset(url: result.destinationURL).loadTracks(withMediaType: .audio)
        XCTAssertTrue(audioTracks.isEmpty, "no synthesized silence")
        assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 1, duration: 3)
    }

    func testRotatedSourceKeepsOrientation() async throws {
        // Natural 960×540 landscape raster rotated 90° → 540×960 portrait presentation.
        var f = Fixture.constant(fps: 30, seconds: 6)
        f.width = 960; f.height = 540
        f.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 540, ty: 0)
        let url = try await write(f)
        let (result, plan, _) = try await cut(url, start: time(15, 10), duration: time(2, 1))
        XCTAssertEqual(plan.raster.output.width, 540)
        XCTAssertEqual(plan.raster.output.height, 960)
        XCTAssertEqual(result.outputFacts.presentationSize.width, 540)
        XCTAssertEqual(result.outputFacts.presentationSize.height, 960)
        assertFrames(try await decodedFrames(result.destinationURL, transform: f.transform, natural: (960, 540)), source: f, start: 1.5, duration: 2)
    }

    func testHLGSourceRangeBecomesSDR() async throws {
        var f = Fixture.constant(fps: 30, seconds: 6, audio: .none)
        f.video = .hevcHLG
        let url = try await write(f)
        let (result, plan, _) = try await cut(url, start: time(21, 10), duration: time(15, 10))
        XCTAssertTrue(plan.reasons.contains { if case .hdr = $0 { return true }; return false })
        XCTAssertEqual(plan.reasons.last, .segment)
        XCTAssertEqual(result.outputFacts.videoDescriptions.first?.transferFunction, .rec709)
        assertFrames(try await decodedFrames(result.destinationURL), source: f, start: 2.1, duration: 1.5)
    }

    func testMultiMinuteSourceCutsOnlyTheRangeQuickly() async throws {
        // 126 s at 24 fps (3024 numbered frames); 121–126 s is the terminal 5 s.
        var f = Fixture.constant(fps: 24, seconds: 126, cueEvery: 1.0, firstCue: 0.5)
        f.width = 360; f.height = 640
        let url = try await write(f)
        let clock = ContinuousClock()
        let started = clock.now
        let (result, _, item) = try await cut(url, start: .seconds(121), duration: .seconds(5))
        let elapsed = clock.now - started
        XCTAssertTrue(item.fullSourceDuration.isSameTime(as: .seconds(126)))
        assertFrames(try await decodedFrames(result.destinationURL, natural: (360, 640)), source: f, start: 121, duration: 5)
        try await assertCues(result.destinationURL, source: f, start: 121, duration: 5)
        // Only the range is decoded: far below the time a whole 126 s render would take.
        XCTAssertLessThan(elapsed, .seconds(30), "range cut took \(elapsed)")
        let outputBytes = try XCTUnwrap(try FileManager.default.attributesOfItem(atPath: result.destinationURL.path)[.size] as? Int64)
        let sourceBytes = try XCTUnwrap(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64)
        XCTAssertLessThan(outputBytes, sourceBytes, "the output is the range, not the source")
    }
}


/// Test-only writer pump: video and audio inputs each pull on their own serial queue until finished. Mutable state is
/// touched only from that input's queue (`@unchecked Sendable` for the AVFoundation callbacks, test fixture only).
private final class FixturePump: @unchecked Sendable {
    private let fixture: ImportRangeSegmentTests.Fixture
    private let video: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let audio: AVAssetWriterInput?
    private let audioFrames: Int
    private var frameIndex = 0
    private var audioWritten = 0

    init(fixture: ImportRangeSegmentTests.Fixture, video: AVAssetWriterInput, adaptor: AVAssetWriterInputPixelBufferAdaptor,
         audio: AVAssetWriterInput?, audioFrames: Int) {
        self.fixture = fixture; self.video = video; self.adaptor = adaptor; self.audio = audio; self.audioFrames = audioFrames
    }

    func run() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { try await self.pumpVideo() }
            if audio != nil { group.addTask { try await self.pumpAudio() } }
            try await group.waitForAll()
        }
    }

    private func pumpVideo() async throws {
        let queue = DispatchQueue(label: "fixture.video")
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            var finished = false
            video.requestMediaDataWhenReady(on: queue) { [self] in
                guard !finished else { return }
                while video.isReadyForMoreMediaData {
                    guard frameIndex < fixture.frameTimes.count else {
                        finished = true; video.markAsFinished(); done.resume(); return
                    }
                    var buffer: CVPixelBuffer?
                    if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) }
                    guard let buffer else {
                        finished = true; video.markAsFinished(); done.resume(throwing: CocoaError(.fileWriteUnknown)); return
                    }
                    ImportRangeSegmentTests.paint(buffer, index: frameIndex, width: fixture.width, height: fixture.height)
                    guard adaptor.append(buffer, withPresentationTime: fixture.frameTimes[frameIndex]) else {
                        finished = true; video.markAsFinished(); done.resume(throwing: CocoaError(.fileWriteUnknown)); return
                    }
                    frameIndex += 1
                }
            }
        }
    }

    private func pumpAudio() async throws {
        guard let input = audio else { return }
        let queue = DispatchQueue(label: "fixture.audio")
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            var finished = false
            input.requestMediaDataWhenReady(on: queue) { [self] in
                guard !finished, let audio = self.audio else { return }
                while audio.isReadyForMoreMediaData {
                    guard audioWritten < audioFrames else {
                        finished = true; audio.markAsFinished(); done.resume(); return
                    }
                    let count = min(ImportRangeSegmentTests.cueRate / 4, audioFrames - audioWritten)
                    guard let sample = try? ImportRangeSegmentTests.pcm(startFrame: audioWritten, frames: count, cues: fixture.cues),
                          audio.append(sample) else {
                        finished = true; audio.markAsFinished(); done.resume(throwing: CocoaError(.fileWriteUnknown)); return
                    }
                    audioWritten += count
                }
            }
        }
    }
}
