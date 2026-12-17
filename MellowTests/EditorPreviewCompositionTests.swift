import AVFoundation
import CoreMedia
import XCTest
@testable import Mellow

/// Synthetic committed media for preview tests: solid-colour H.264 QuickTime clips with an optional tone track.
enum PreviewMediaFixture {
    struct Spec {
        var width = 540, height = 960
        var transform: CGAffineTransform = .identity
        /// Frame duration in 1/600 s (20 = 30 fps, 25 = 24 fps).
        var frameDuration600: Int64 = 20
        var frames = 30
        /// BGRA solid colour.
        var bgr: (UInt8, UInt8, UInt8) = (0, 0, 255)
        var audio = false
        /// Phase 7 Framing: BGR per quadrant in natural pixel space (top-leading, top-trailing, bottom-leading,
        /// bottom-trailing) instead of the solid colour.
        var quadrants: [(UInt8, UInt8, UInt8)]? = nil
        /// Peak of the 440 Hz test tone (16-bit units; 8000 ≈ 0.24 of full scale).
        var toneAmplitude: Double = 8000
    }

    static func write(_ spec: Spec, to url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: spec.width, AVVideoHeightKey: spec.height,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]])
        input.expectsMediaDataInRealTime = false
        input.transform = spec.transform
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: spec.width, kCVPixelBufferHeightKey as String: spec.height])
        writer.add(input)
        var audioInput: AVAssetWriterInput?
        if spec.audio {
            let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
                                                                              AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000])
            audio.expectsMediaDataInRealTime = false
            writer.add(audio)
            audioInput = audio
        }
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        let frameDuration = CMTime(value: spec.frameDuration600, timescale: 600)
        let audioTotal = Int(Double(spec.frames) * frameDuration.seconds * 44_100)
        var asbd = AudioStreamBasicDescription(mSampleRate: 44_100, mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
                                               mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1,
                                               mBitsPerChannel: 16, mReserved: 0)
        var audioFormat: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil,
                                       extensions: nil, formatDescriptionOut: &audioFormat)

        func makeFrame() -> CVPixelBuffer? {
            guard let pool = adaptor.pixelBufferPool else { return nil }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let pixels = buffer else { return nil }
            CVPixelBufferLockBaseAddress(pixels, [])
            let base = CVPixelBufferGetBaseAddress(pixels)!.assumingMemoryBound(to: UInt8.self)
            let rowBytes = CVPixelBufferGetBytesPerRow(pixels)
            for y in 0..<spec.height {
                let row = base + y * rowBytes
                for x in 0..<spec.width {
                    var colour = spec.bgr
                    if let quadrants = spec.quadrants {
                        colour = quadrants[(y < spec.height / 2 ? 0 : 2) + (x < spec.width / 2 ? 0 : 1)]
                    }
                    row[x * 4] = colour.0; row[x * 4 + 1] = colour.1; row[x * 4 + 2] = colour.2; row[x * 4 + 3] = 255
                }
            }
            CVPixelBufferUnlockBaseAddress(pixels, [])
            return pixels
        }

        func makeAudio(from offset: Int, count: Int) -> CMSampleBuffer? {
            var samples = [Int16](repeating: 0, count: count)
            for i in 0..<count { samples[i] = Int16(spec.toneAmplitude * sin(2 * .pi * 440 * Double(offset + i) / 44_100)) }
            var block: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: count * 2, blockAllocator: nil,
                                               customBlockSource: nil, offsetToData: 0, dataLength: count * 2, flags: 0, blockBufferOut: &block)
            samples.withUnsafeBytes { raw in
                _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block!, offsetIntoDestination: 0, dataLength: count * 2)
            }
            var sample: CMSampleBuffer?
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 44_100),
                                            presentationTimeStamp: CMTime(value: CMTimeValue(offset), timescale: 44_100), decodeTimeStamp: .invalid)
            CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil,
                                 formatDescription: audioFormat, sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
                                 sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample)
            return sample
        }

        // Pull model on both inputs: the writer asks for whichever track it needs next, so interleaving
        // never stalls.
        let queue = DispatchQueue(label: "preview-fixture-writer")
        let group = DispatchGroup()
        var frame = 0, audioWritten = 0, videoDone = false, audioDone = false
        group.enter()
        input.requestMediaDataWhenReady(on: queue) {
            while input.isReadyForMoreMediaData, frame < spec.frames {
                guard let pixels = makeFrame() else { break }
                adaptor.append(pixels, withPresentationTime: CMTimeMultiply(frameDuration, multiplier: Int32(frame)))
                frame += 1
            }
            if (frame >= spec.frames || writer.status != .writing), !videoDone {
                videoDone = true
                input.markAsFinished()
                group.leave()
            }
        }
        if let audioInput {
            group.enter()
            audioInput.requestMediaDataWhenReady(on: queue) {
                while audioInput.isReadyForMoreMediaData, audioWritten < audioTotal {
                    let count = min(2205, audioTotal - audioWritten)
                    guard let sample = makeAudio(from: audioWritten, count: count) else { break }
                    audioInput.append(sample)
                    audioWritten += count
                }
                if (audioWritten >= audioTotal || writer.status != .writing), !audioDone {
                    audioDone = true
                    audioInput.markAsFinished()
                    group.leave()
                }
            }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            group.notify(queue: queue) { continuation.resume() }
        }
        writer.endSession(atSourceTime: CMTimeMultiply(frameDuration, multiplier: Int32(spec.frames)))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }
}

/// Resolves relative paths inside one scratch directory, like the committed-media resolver.
struct DirectoryPreviewResolver: ProjectMediaURLResolving {
    let root: URL

    func committedMediaURL(for path: RelativeMediaPath) async throws -> URL {
        let url = root.appendingPathComponent(path.value)
        guard FileManager.default.fileExists(atPath: url.path) else { throw ProjectMediaStoreError.mediaMissing }
        return url
    }
}

final class EditorPreviewCompositionTests: XCTestCase {
    private var scratch: URL!
    private let projectID = UUID()

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    // MARK: Helpers

    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    private func clip(_ name: String, duration600: Int64, order: Int, framing: ClipFraming? = nil, trimStart600: Int64 = 0,
                      source600: Int64? = nil) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                     sourceDuration: time(source600 ?? duration600), trimStart: time(trimStart600), trimDuration: time(duration600),
                     framing: framing, sortOrder: order)
    }

    private func writeMedia(_ name: String, _ spec: PreviewMediaFixture.Spec) async throws {
        let dir = scratch.appendingPathComponent("Media", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try await PreviewMediaFixture.write(spec, to: dir.appendingPathComponent("\(name).mov"))
    }

    private func request(_ clips: [VlogClip]) -> PreviewCompositionRequest {
        PreviewCompositionRequest(projectID: projectID, orientation: .portrait9x16, clips: clips.map(PreviewSourceClip.init))
    }

    private var builder: VideoCompositionBuilder { VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch)) }

    /// Centre pixel (B, G, R) of the composed frame at `seconds`.
    private func centreColour(_ built: BuiltPreviewComposition, at seconds: Double) async throws -> (Int, Int, Int) {
        let generator = AVAssetImageGenerator(asset: built.asset)
        generator.videoComposition = built.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600))
        XCTAssertEqual(image.width, 1080)
        XCTAssertEqual(image.height, 1920)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: -CGFloat(image.width / 2), y: -CGFloat(image.height / 2), width: CGFloat(image.width), height: CGFloat(image.height)))
        return (Int(pixel[2]), Int(pixel[1]), Int(pixel[0]))
    }

    private func assertColour(_ actual: (Int, Int, Int), _ expected: (UInt8, UInt8, UInt8), _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Double(actual.0), Double(expected.0), accuracy: 24, "B " + message, file: file, line: line)
        XCTAssertEqual(Double(actual.1), Double(expected.1), accuracy: 24, "G " + message, file: file, line: line)
        XCTAssertEqual(Double(actual.2), Double(expected.2), accuracy: 24, "R " + message, file: file, line: line)
    }

    // MARK: Eligibility (ARCHITECTURE §46, ADR-026, ADR-052)

    func testHealthyProjectPlaysInFullInCommittedOrder() throws {
        let a = try clip("a", duration600: 600, order: 0), b = try clip("b", duration600: 900, order: 1)
        let plan = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: [a.id: .available], selectedClipID: b.id)
        XCTAssertEqual(plan.eligibility, .fullProject)
        XCTAssertEqual(plan.request?.clips.map(\.clipID), [a.id, b.id], "selection never changes the full request")
    }

    func testUnavailableClipBlocksFullPreviewAndPlaysOnlyTheSelectedHealthyClip() throws {
        let a = try clip("a", duration600: 600, order: 0), b = try clip("b", duration600: 900, order: 1)
        let availability: [UUID: ClipAvailability] = [a.id: .unavailable(.mediaMissing), b.id: .available]
        let healthy = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: availability, selectedClipID: b.id)
        XCTAssertEqual(healthy.eligibility, .selectedClipOnly(b.id))
        XCTAssertEqual(healthy.request?.clips.map(\.clipID), [b.id], "the unavailable Clip is never silently skipped into a full preview")
        XCTAssertTrue(healthy.eligibility.isFullPreviewBlocked)
        let onUnavailable = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: availability, selectedClipID: a.id)
        XCTAssertEqual(onUnavailable.eligibility, .blocked)
        XCTAssertNil(onUnavailable.request)
        let noSelection = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: availability, selectedClipID: nil)
        XCTAssertEqual(noSelection.eligibility, .blocked)
    }

    func testEmptyProjectHasNothingToPreview() {
        let plan = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [], availability: [:], selectedClipID: nil)
        XCTAssertEqual(plan.eligibility, .empty)
        XCTAssertNil(plan.request)
        XCTAssertFalse(plan.eligibility.isFullPreviewBlocked)
    }

    func testNotYetEvaluatedAvailabilityCountsAsAvailable() throws {
        let a = try clip("a", duration600: 600, order: 0)
        XCTAssertEqual(PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a], availability: [:], selectedClipID: a.id).eligibility, .fullProject)
    }

    func testPlanChangesWithEveryCompositionInput() throws {
        let a = try clip("a", duration600: 600, order: 0), b = try clip("b", duration600: 900, order: 1)
        let base = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: [:], selectedClipID: a.id)
        XCTAssertNotEqual(base, PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [b, a], availability: [:], selectedClipID: a.id), "reorder")
        XCTAssertNotEqual(base, PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a], availability: [:], selectedClipID: a.id), "delete")
        let trimmed = try clip("b", duration600: 600, order: 1)
        XCTAssertNotEqual(base.request?.clips.last, PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, trimmed], availability: [:], selectedClipID: a.id).request?.clips.last, "trim")
        XCTAssertEqual(base, PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: [a, b], availability: [:], selectedClipID: b.id), "selection alone keeps the full plan")
    }

    // MARK: Timeline

    func testTimelineConcatenatesMixedRateClipDurationsExactly() throws {
        // The device fixture's clip 8 → 9 boundary: 2260/600 s (30 fps) then 1900/600 s (24 fps).
        let a = try clip("a", duration600: 2260, order: 0), b = try clip("b", duration600: 1900, order: 1)
        let timeline = PreviewTimeline(clips: [a, b].map(PreviewSourceClip.init))
        XCTAssertEqual(timeline.duration, CMTime(value: 4160, timescale: 600))
        XCTAssertEqual(timeline.start(of: b.id), CMTime(value: 2260, timescale: 600))
        XCTAssertEqual(timeline.clipID(at: .zero), a.id)
        XCTAssertEqual(timeline.clipID(at: CMTime(value: 2259, timescale: 600)), a.id)
        XCTAssertEqual(timeline.clipID(at: CMTime(value: 2260, timescale: 600)), b.id, "a boundary belongs to the Clip that starts there")
        XCTAssertEqual(timeline.clipID(at: timeline.duration), b.id, "the end belongs to the last Clip")
        XCTAssertEqual(timeline.clipID(at: CMTime(value: -1, timescale: 600)), a.id)
        XCTAssertNil(PreviewTimeline(clips: []).clipID(at: .zero))
    }

    // MARK: Geometry (Fill + Crop on the 1080p canvas)

    private let canvas = CGSize(width: 1080, height: 1920)

    private func mapped(_ size: CGSize, _ transform: CGAffineTransform, framing: ClipFraming? = nil) -> CGRect {
        CGRect(origin: .zero, size: size).applying(PreviewCanvasGeometry.transform(naturalSize: size, preferredTransform: transform, canvas: canvas, framing: framing))
    }

    private func assertRect(_ rect: CGRect, _ expected: CGRect, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(rect.minX, expected.minX, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.minY, expected.minY, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.width, expected.width, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.height, expected.height, accuracy: 0.01, file: file, line: line)
    }

    func testPortraitWorkingMediaFillsTheCanvasExactly() {
        assertRect(mapped(CGSize(width: 1080, height: 1920), .identity), CGRect(x: 0, y: 0, width: 1080, height: 1920))
        // A smaller no-upscale working raster (ADR-047) is scaled at render time, never re-encoded.
        assertRect(mapped(CGSize(width: 720, height: 1280), .identity), CGRect(x: 0, y: 0, width: 1080, height: 1920))
    }

    func testRotatedRecordingIsPresentedUprightOnThePortraitCanvas() {
        let rotate90 = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        assertRect(mapped(CGSize(width: 1920, height: 1080), rotate90), CGRect(x: 0, y: 0, width: 1080, height: 1920))
        let rotate270 = CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: 1920)
        assertRect(mapped(CGSize(width: 1920, height: 1080), rotate270), CGRect(x: 0, y: 0, width: 1080, height: 1920))
    }

    func testOtherPortraitAspectIsFilledAndCentreCropped() {
        // 3:4 portrait: fill height (×1.333), crop the sides evenly.
        assertRect(mapped(CGSize(width: 1080, height: 1440), .identity), CGRect(x: -180, y: 0, width: 1440, height: 1920))
    }

    func testStoredFramingMovesTheCropAndNeverExposesEmptyCanvas() {
        let left = mapped(CGSize(width: 1080, height: 1440), .identity, framing: ClipFraming(normalizedCenterX: 0, normalizedCenterY: 0.5, scale: 1))
        assertRect(left, CGRect(x: 0, y: 0, width: 1440, height: 1920))
        let zoomed = mapped(CGSize(width: 1080, height: 1920), .identity, framing: ClipFraming(normalizedCenterX: 0.5, normalizedCenterY: 0.5, scale: 2))
        assertRect(zoomed, CGRect(x: -540, y: -960, width: 2160, height: 3840))
        let invalid = mapped(CGSize(width: 1080, height: 1920), .identity, framing: ClipFraming(normalizedCenterX: .nan, normalizedCenterY: 9, scale: 0.2))
        XCTAssertLessThanOrEqual(invalid.minX, 0); XCTAssertLessThanOrEqual(invalid.minY, 0)
        XCTAssertGreaterThanOrEqual(invalid.maxX, 1080); XCTAssertGreaterThanOrEqual(invalid.maxY, 1920)
    }

    // MARK: Builder over real committed media

    func testBuilderConcatenatesMixedFrameRatesAudioAndSilenceOnThe30fpsCanvas() async throws {
        try await writeMedia("red30", .init(frameDuration600: 20, frames: 30, bgr: (0, 0, 255), audio: true))
        try await writeMedia("green24", .init(frameDuration600: 25, frames: 24, bgr: (0, 255, 0), audio: false))
        try await writeMedia("blue30", .init(width: 960, height: 540, transform: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 540, ty: 0),
                                             frameDuration600: 20, frames: 30, bgr: (255, 0, 0), audio: true))
        let clips = [try clip("red30", duration600: 600, order: 0), try clip("green24", duration600: 600, order: 1), try clip("blue30", duration600: 600, order: 2)]
        let built = try await builder.build(request(clips))

        XCTAssertEqual(built.timeline.duration, CMTime(value: 1800, timescale: 600))
        let assetDuration = try await built.asset.load(.duration)
        XCTAssertEqual(CMTimeCompare(assetDuration, CMTime(value: 1800, timescale: 600)), 0)
        XCTAssertEqual(built.videoComposition.frameDuration, CMTime(value: 1, timescale: 30), "30 fps project timing")
        XCTAssertEqual(built.videoComposition.renderSize, CGSize(width: 1080, height: 1920))
        XCTAssertEqual(built.videoComposition.colorPrimaries, AVVideoColorPrimaries_ITU_R_709_2)
        XCTAssertEqual(built.videoComposition.colorTransferFunction, AVVideoTransferFunction_ITU_R_709_2)
        XCTAssertEqual(built.videoComposition.colorYCbCrMatrix, AVVideoYCbCrMatrix_ITU_R_709_2)
        let ranges = built.videoComposition.instructions.map(\.timeRange)
        XCTAssertEqual(ranges.map(\.start), [0, 600, 1200].map { CMTime(value: $0, timescale: 600) })
        XCTAssertEqual(ranges.map(\.duration), Array(repeating: CMTime(value: 600, timescale: 600), count: 3), "contiguous, no gaps, no overlaps")

        // Audio: the two sounding Clips, silence (an empty edit) for the clip without audio.
        let audioTracks = try await built.asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(audioTracks.count, 1)
        let audioSegments = try await audioTracks[0].load(.segments).filter { !$0.isEmpty }.map(\.timeMapping.target)
        XCTAssertEqual(audioSegments.count, 2)
        XCTAssertEqual(audioSegments.first?.start, .zero)
        XCTAssertEqual(CMTimeCompare(audioSegments.last?.start ?? .invalid, CMTime(value: 1200, timescale: 600)), 0)
        let videoTracks = try await built.asset.loadTracks(withMediaType: .video)
        XCTAssertEqual(videoTracks.count, 1, "one direct-concatenation video track")

        // Order and orientation as rendered: each Clip's own colour fills the canvas centre.
        let first = try await centreColour(built, at: 0.5)
        let second = try await centreColour(built, at: 1.5)
        let third = try await centreColour(built, at: 2.5)
        assertColour(first, (0, 0, 255), "clip 1")
        assertColour(second, (0, 255, 0), "clip 2 (24 fps)")
        assertColour(third, (255, 0, 0), "clip 3 (rotated landscape-raster portrait)")
    }

    func testRenderedFramesAcrossA30To24BoundaryAreEvenlyTimedAndNeverBlack() async throws {
        try await writeMedia("a30", .init(frameDuration600: 20, frames: 30, bgr: (0, 0, 255), audio: true))
        try await writeMedia("b24", .init(frameDuration600: 25, frames: 24, bgr: (0, 255, 0), audio: true))
        let built = try await builder.build(request([try clip("a30", duration600: 600, order: 0), try clip("b24", duration600: 600, order: 1)]))

        let reader = try AVAssetReader(asset: built.asset)
        let tracks = try await built.asset.loadTracks(withMediaType: .video)
        let output = AVAssetReaderVideoCompositionOutput(videoTracks: tracks, videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        output.videoComposition = built.videoComposition
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var times: [CMTime] = []
        var darkFrames = 0
        while let sample = output.copyNextSampleBuffer() {
            times.append(CMSampleBufferGetPresentationTimeStamp(sample))
            if let pixels = CMSampleBufferGetImageBuffer(sample) {
                CVPixelBufferLockBaseAddress(pixels, .readOnly)
                let base = CVPixelBufferGetBaseAddress(pixels)!.assumingMemoryBound(to: UInt8.self)
                let centre = base + (CVPixelBufferGetHeight(pixels) / 2) * CVPixelBufferGetBytesPerRow(pixels) + (CVPixelBufferGetWidth(pixels) / 2) * 4
                if Int(centre[0]) + Int(centre[1]) + Int(centre[2]) < 60 { darkFrames += 1 }
                CVPixelBufferUnlockBaseAddress(pixels, .readOnly)
            }
        }
        XCTAssertEqual(reader.status, .completed)
        // 30 fps project timing: every composed frame sits on the 1/30 s grid. The 30 fps Clip yields all 30;
        // in the 24 fps Clip the reader skips grid points whose source frame did not change (a player shows the
        // previous frame there), so no gap is longer than two grid steps.
        for time in times {
            let grid = (time.seconds * 30).rounded()
            XCTAssertEqual(time.seconds * 30, grid, accuracy: 0.001, "\(time.seconds) s is on the 1/30 s grid")
        }
        XCTAssertEqual(times.filter { $0.seconds < 1 - 0.0001 }.count, 30, "first Clip: every 30 fps frame")
        XCTAssertTrue(times.contains { abs($0.seconds - 1) < 0.0005 }, "the second Clip starts exactly at the join")
        XCTAssertEqual(times.filter { $0.seconds >= 1 - 0.0001 }.count, 24, "second Clip: each 24 fps source frame once")
        for (earlier, later) in zip(times, times.dropFirst()) {
            XCTAssertGreaterThan(later.seconds, earlier.seconds)
            XCTAssertLessThanOrEqual(later.seconds - earlier.seconds, 2.0 / 30 + 0.0005, "no frozen span longer than two project frames")
        }
        XCTAssertEqual(darkFrames, 0, "no black frame at the 30 → 24 fps join")
    }

    func testEffectiveTrimSelectsTheSourceRange() async throws {
        try await writeMedia("long", .init(frameDuration600: 20, frames: 60, bgr: (0, 0, 255), audio: true))
        let trimmed = try clip("long", duration600: 600, order: 0, trimStart600: 300, source600: 1200)
        let built = try await builder.build(request([trimmed]))
        XCTAssertEqual(built.timeline.duration, CMTime(value: 600, timescale: 600))
        let segment = try await built.asset.loadTracks(withMediaType: .video)[0].load(.segments).first { !$0.isEmpty }
        XCTAssertEqual(CMTimeCompare(segment?.timeMapping.source.start ?? .invalid, CMTime(value: 300, timescale: 600)), 0)
        XCTAssertEqual(CMTimeCompare(segment?.timeMapping.target.start ?? .invalid, .zero), 0)
    }

    func testMissingMediaFailsTheBuildForThatClip() async throws {
        try await writeMedia("present", .init())
        let present = try clip("present", duration600: 600, order: 0), missing = try clip("missing", duration600: 600, order: 1)
        do {
            _ = try await builder.build(request([present, missing]))
            XCTFail("expected a failure")
        } catch let error as PreviewCompositionError {
            XCTAssertEqual(error, .mediaMissing(clipID: missing.id))
        }
    }

    func testUnreadableMediaFailsTheBuildForThatClip() async throws {
        let dir = scratch.appendingPathComponent("Media", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data((0..<4096).map { UInt8($0 % 251) }).write(to: dir.appendingPathComponent("garbage.mov"))
        let garbage = try clip("garbage", duration600: 600, order: 0)
        do {
            _ = try await builder.build(request([garbage]))
            XCTFail("expected a failure")
        } catch let error as PreviewCompositionError {
            XCTAssertEqual(error, .mediaUnreadable(clipID: garbage.id))
        }
    }

    func testBuildingReadsButNeverChangesOrCopiesCommittedMedia() async throws {
        try await writeMedia("keep", .init(audio: true))
        let media = scratch.appendingPathComponent("Media/keep.mov")
        let before = try Data(contentsOf: media)
        let listing = try FileManager.default.contentsOfDirectory(atPath: scratch.appendingPathComponent("Media").path)
        _ = try await builder.build(request([try clip("keep", duration600: 600, order: 0)]))
        let after = try Data(contentsOf: media)
        XCTAssertEqual(after, before)
        let listingAfter = try FileManager.default.contentsOfDirectory(atPath: scratch.appendingPathComponent("Media").path)
        XCTAssertEqual(listingAfter, listing, "no derived file")
    }

    func testEmptyRequestIsRejected() async {
        do {
            _ = try await builder.build(request([]))
            XCTFail("expected a failure")
        } catch {
            XCTAssertEqual(error as? PreviewCompositionError, .emptyRequest)
        }
    }

    // MARK: Real AVPlayer

    @MainActor
    func testRealPlayerBecomesReadyAndAdvancesThroughTheComposition() async throws {
        try await writeMedia("p30", .init(frameDuration600: 20, frames: 30, bgr: (0, 0, 255), audio: true))
        try await writeMedia("p24", .init(frameDuration600: 25, frames: 24, bgr: (0, 255, 0), audio: false))
        let built = try await builder.build(request([try clip("p30", duration600: 600, order: 0), try clip("p24", duration600: 600, order: 1)]))
        let engine = AVPreviewPlaybackEngine()
        engine.avPlayer.isMuted = true
        engine.load(built)
        let item = try XCTUnwrap(engine.avPlayer.currentItem)
        let deadline = Date().addingTimeInterval(10)
        while item.status == .unknown, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(item.status, .readyToPlay, String(describing: item.error))
        engine.avPlayer.play()
        while engine.avPlayer.currentTime().seconds < 1.2, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertGreaterThanOrEqual(engine.avPlayer.currentTime().seconds, 1.2, "playback crosses the 30 → 24 fps boundary")
        engine.pause()
        engine.unload()
        XCTAssertNil(engine.avPlayer.currentItem, "unload drops every media reference of the item")
    }

    /// Scrub-to-zero on the real player: an exact zero-tolerance seek back from the second Clip lands on
    /// time zero and shows the first Clip's first frame.
    @MainActor
    func testRealPlayerSeekToZeroShowsTheFirstFrame() async throws {
        try await writeMedia("z1", .init(frameDuration600: 20, frames: 30, bgr: (0, 0, 255), audio: true))
        try await writeMedia("z2", .init(frameDuration600: 25, frames: 24, bgr: (0, 255, 0), audio: true))
        let built = try await builder.build(request([try clip("z1", duration600: 600, order: 0), try clip("z2", duration600: 600, order: 1)]))
        let engine = AVPreviewPlaybackEngine()
        engine.avPlayer.isMuted = true
        engine.load(built)
        let item = try XCTUnwrap(engine.avPlayer.currentItem)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        item.add(output)
        let deadline = Date().addingTimeInterval(10)
        while item.status == .unknown, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(item.status, .readyToPlay, String(describing: item.error))
        engine.avPlayer.play()
        while engine.avPlayer.currentTime().seconds < 1.2, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        engine.pause()
        XCTAssertGreaterThanOrEqual(engine.avPlayer.currentTime().seconds, 1.2)

        let finished = await withCheckedContinuation { continuation in engine.seek(to: .zero) { continuation.resume(returning: $0) } }
        XCTAssertTrue(finished)
        XCTAssertEqual(CMTimeCompare(engine.avPlayer.currentTime(), .zero), 0, "exactly at the start")
        var centre: (Int, Int, Int)?
        while centre == nil, Date() < deadline {
            if let pixels = output.copyPixelBuffer(forItemTime: .zero, itemTimeForDisplay: nil) {
                CVPixelBufferLockBaseAddress(pixels, .readOnly)
                let base = CVPixelBufferGetBaseAddress(pixels)!.assumingMemoryBound(to: UInt8.self)
                let p = base + (CVPixelBufferGetHeight(pixels) / 2) * CVPixelBufferGetBytesPerRow(pixels) + (CVPixelBufferGetWidth(pixels) / 2) * 4
                centre = (Int(p[0]), Int(p[1]), Int(p[2]))
                CVPixelBufferUnlockBaseAddress(pixels, .readOnly)
            } else {
                try await Task.sleep(for: .milliseconds(20))
            }
        }
        let shown = try XCTUnwrap(centre, "a frame is available at time zero")
        assertColour(shown, (0, 0, 255), "the first Clip's first frame, not the second Clip")
        engine.unload()
    }

    /// The timeline follow predicts the visible Clip from the composition frame grid. Checked against what the
    /// real player hands out for display: at every sampled host time, the frame the player delivers lies on the
    /// grid at or before the item time (inside a 24 fps Clip a grid point whose source frame did not change
    /// repeats the previous frame), and its colour is the Clip `PreviewTimeline` assigns to the predicted grid
    /// frame — including a Clip start that falls between grid frames (610/600 s) and both 30 ↔ 24 fps joins.
    @MainActor
    func testRealPlayerShowsTheGridFrameThePredictionAssumes() async throws {
        try await writeMedia("g1", .init(frameDuration600: 20, frames: 31, bgr: (0, 0, 255), audio: true))
        try await writeMedia("g2", .init(frameDuration600: 25, frames: 24, bgr: (0, 255, 0), audio: true))
        try await writeMedia("g3", .init(frameDuration600: 20, frames: 30, bgr: (255, 0, 0), audio: false))
        let clips = [try clip("g1", duration600: 610, order: 0), try clip("g2", duration600: 600, order: 1),
                     try clip("g3", duration600: 600, order: 2)]
        let built = try await builder.build(request(clips))
        let colourOfClip: [UUID: Int] = [clips[0].id: 2, clips[1].id: 1, clips[2].id: 0]   // dominant BGR channel
        let engine = AVPreviewPlaybackEngine()
        engine.avPlayer.isMuted = true
        engine.load(built)
        let item = try XCTUnwrap(engine.avPlayer.currentItem)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        item.add(output)
        let deadline = Date().addingTimeInterval(15)
        while item.status == .unknown, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(item.status, .readyToPlay, String(describing: item.error))
        engine.avPlayer.play()
        var checked = 0, crossings = Set<UUID>()
        while engine.avPlayer.currentTime().seconds < 2.9, Date() < deadline {
            let host = CACurrentMediaTime()
            let itemTime = output.itemTime(forHostTime: host)
            var shown = CMTime.invalid
            if itemTime.isNumeric, itemTime > .zero, let pixels = output.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: &shown), shown.isNumeric {
                let predicted = EditorPreviewController.visibleFrame(at: itemTime, frameDuration: built.videoComposition.frameDuration)
                XCTAssertLessThanOrEqual(shown.seconds, predicted.seconds + 0.0005, "frame shown at \(itemTime.seconds) s")
                XCTAssertGreaterThan(shown.seconds, predicted.seconds - 2.0 / 30, "frame shown at \(itemTime.seconds) s")
                let clipID = try XCTUnwrap(built.timeline.clipID(at: predicted))
                CVPixelBufferLockBaseAddress(pixels, .readOnly)
                let base = CVPixelBufferGetBaseAddress(pixels)!.assumingMemoryBound(to: UInt8.self)
                let p = base + (CVPixelBufferGetHeight(pixels) / 2) * CVPixelBufferGetBytesPerRow(pixels) + (CVPixelBufferGetWidth(pixels) / 2) * 4
                let channels = [Int(p[0]), Int(p[1]), Int(p[2])]
                CVPixelBufferUnlockBaseAddress(pixels, .readOnly)
                XCTAssertEqual(channels.firstIndex(of: channels.max()!), colourOfClip[clipID], "frame \(shown.seconds) s shows the predicted Clip")
                crossings.insert(clipID)
                checked += 1
            }
            try await Task.sleep(for: .milliseconds(3))
        }
        engine.unload()
        XCTAssertGreaterThan(checked, 20, "enough displayed frames sampled")
        XCTAssertEqual(crossings.count, 3, "samples on both sides of both boundaries")
    }

    @MainActor
    func testSyntheticUITestCompositionIsPlayable() async throws {
        let clips = [try clip("x", duration600: 600, order: 0), try clip("y", duration600: 300, order: 1)]
        let built = try await SyntheticPreviewCompositionBuilder().build(request(clips))
        XCTAssertEqual(built.timeline.duration, CMTime(value: 900, timescale: 600))
        let engine = AVPreviewPlaybackEngine()
        engine.load(built)
        let item = try XCTUnwrap(engine.avPlayer.currentItem)
        let deadline = Date().addingTimeInterval(10)
        while item.status == .unknown, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(item.status, .readyToPlay, String(describing: item.error))
        engine.avPlayer.play()
        while engine.avPlayer.currentTime().seconds < 0.6, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertGreaterThanOrEqual(engine.avPlayer.currentTime().seconds, 0.6, "status \(engine.avPlayer.timeControlStatus.rawValue) reason \(String(describing: engine.avPlayer.reasonForWaitingToPlay))")
        engine.unload()
    }
}
