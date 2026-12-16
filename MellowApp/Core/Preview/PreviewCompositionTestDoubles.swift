#if DEBUG
import AVFoundation
import Foundation

/// Seeded UI-test Editor routes have Clips without media files. This builder gives them a real, playable
/// composition of the same timeline: one tiny generated movie (1 s, 64×112, grey ramp, kept in the app's
/// temporary directory, never Project media) repeated to fill every Clip's span, placed with the same
/// canvas geometry as production. Play / pause, the transport, Clip boundaries and selection-follow can be
/// exercised end to end. Never Release, never on a route with real media.
///
/// With the sync trace (`-previewSyncTrace`) every Clip is instead a solid colour (red, green, blue, cycling
/// in Clip order) so a screen recording shows on which frame each Clip becomes visible.
struct SyntheticPreviewCompositionBuilder: PreviewCompositionBuilding {
    static let sourceDuration = CMTime(value: 30, timescale: 30)
    private static let size = CGSize(width: 64, height: 112)

    func build(_ request: PreviewCompositionRequest) async throws -> BuiltPreviewComposition {
        guard !request.clips.isEmpty else { throw PreviewCompositionError.emptyRequest }
        let timeline = PreviewTimeline(clips: request.clips)
        let source = AVURLAsset(url: try await Self.sourceURL())
        guard let sourceVideo = try await source.loadTracks(withMediaType: .video).first else { throw PreviewCompositionError.assemblyFailed }
        let sourceRange = try await sourceVideo.load(.timeRange)
        let composition = AVMutableComposition()
        guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw PreviewCompositionError.assemblyFailed
        }
        let canvas = PreviewCanvasGeometry.canvasSize(for: request.orientation)
        var instructions: [AVVideoCompositionInstructionProtocol] = []
        for segment in timeline.segments {
            var cursor = segment.start
            while CMTimeCompare(cursor, segment.end) < 0 {
                let chunk = CMTimeMinimum(sourceRange.duration, CMTimeSubtract(segment.end, cursor))
                try track.insertTimeRange(CMTimeRange(start: sourceRange.start, duration: chunk), of: sourceVideo, at: cursor)
                cursor = CMTimeAdd(cursor, chunk)
            }
            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: segment.start, duration: segment.duration)
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
            if PreviewSyncTrace.isEnabled, let index = timeline.segments.firstIndex(where: { $0.clipID == segment.clipID }) {
                let rgb: [CGFloat] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]][index % 3]
                instruction.backgroundColor = CGColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
                layer.setOpacity(0, at: segment.start)
            }
            let framing = request.clips.first { $0.clipID == segment.clipID }?.framing
            layer.setTransform(PreviewCanvasGeometry.transform(naturalSize: Self.size, preferredTransform: .identity, canvas: canvas, framing: framing),
                               at: segment.start)
            instruction.layerInstructions = [layer]
            instructions.append(instruction)
        }
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = canvas
        videoComposition.frameDuration = VideoCompositionBuilder.frameDuration
        videoComposition.instructions = instructions
        guard let asset = composition.copy() as? AVComposition, let video = videoComposition.copy() as? AVVideoComposition else {
            throw PreviewCompositionError.assemblyFailed
        }
        return BuiltPreviewComposition(asset: asset, videoComposition: video, request: request, timeline: timeline)
    }

    /// The generated source movie, written once per install.
    static func sourceURL() async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("uitest-preview-source.mov")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let partial = url.deletingLastPathComponent().appendingPathComponent("uitest-preview-source-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: partial, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264,
                                                                          AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height)])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width), kCVPixelBufferHeightKey as String: Int(size.height)])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? PreviewCompositionError.assemblyFailed }
        writer.startSession(atSourceTime: .zero)
        let frames = Int(sourceDuration.value)
        for index in 0..<frames {
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing else { throw writer.error ?? PreviewCompositionError.assemblyFailed }
                try await Task.sleep(for: .milliseconds(2))
            }
            guard let pool = adaptor.pixelBufferPool else { throw PreviewCompositionError.assemblyFailed }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let pixels = buffer else { throw PreviewCompositionError.assemblyFailed }
            CVPixelBufferLockBaseAddress(pixels, [])
            memset(CVPixelBufferGetBaseAddress(pixels), Int32(60 + index * 4), CVPixelBufferGetDataSize(pixels))
            CVPixelBufferUnlockBaseAddress(pixels, [])
            adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: 30))
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: sourceDuration)
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? PreviewCompositionError.assemblyFailed }
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.moveItem(at: partial, to: url)
        } else {
            try? FileManager.default.removeItem(at: partial)
        }
        return url
    }
}
#endif
