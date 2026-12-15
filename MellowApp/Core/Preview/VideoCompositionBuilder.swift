import AVFoundation
import Foundation

/// A built preview: an immutable composition and video composition over the Project's committed working
/// media (no rendered file, no copy, ARCHITECTURE §46), plus the timeline it realises.
struct BuiltPreviewComposition: @unchecked Sendable {
    // Immutable copies only (`AVComposition` / `AVVideoComposition`), handed off once from the builder to
    // the Main-Actor player and never mutated afterwards — the reason the wrapper may cross actors.
    let asset: AVComposition
    let videoComposition: AVVideoComposition
    let request: PreviewCompositionRequest
    let timeline: PreviewTimeline
}

enum PreviewCompositionError: Error, Equatable {
    /// A Clip's committed media file does not exist (or resolves outside the Mellow root).
    case mediaMissing(clipID: UUID)
    /// The file exists but has no usable video track or could not be read.
    case mediaUnreadable(clipID: UUID)
    /// The request has no Clips.
    case emptyRequest
    /// AVFoundation refused to assemble the composition.
    case assemblyFailed
}

protocol PreviewCompositionBuilding: Sendable {
    func build(_ request: PreviewCompositionRequest) async throws -> BuiltPreviewComposition
}

/// Shared `VideoCompositionBuilder` (ADR-013): Clip order, effective trim, source display transform,
/// Fill + Crop / framing on the 1080p Project canvas, 30 fps project timing, the shared SDR Rec.709
/// interpretation and the Clips' own audio. Direct concatenation — no transitions, no fades. A Clip without
/// an audio track is silent for its span.
///
/// Front-camera Clips are already mirrored in their committed file (the capture connection records them
/// mirrored), so nothing is mirrored again here.
struct VideoCompositionBuilder: PreviewCompositionBuilding {
    /// ADR-013 project timing.
    static let frameDuration = CMTime(value: 1, timescale: 30)

    let resolver: any ProjectMediaURLResolving

    func build(_ request: PreviewCompositionRequest) async throws -> BuiltPreviewComposition {
        guard !request.clips.isEmpty else { throw PreviewCompositionError.emptyRequest }
        let canvas = PreviewCanvasGeometry.canvasSize(for: request.orientation)
        let timeline = PreviewTimeline(clips: request.clips)

        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw PreviewCompositionError.assemblyFailed
        }
        var audioTrack: AVMutableCompositionTrack?
        var instructions: [AVVideoCompositionInstructionProtocol] = []

        for (clip, segment) in zip(request.clips, timeline.segments) {
            try Task.checkCancellation()
            let url: URL
            do {
                url = try await resolver.committedMediaURL(for: clip.mediaRelativePath)
            } catch ProjectMediaStoreError.mediaMissing, ProjectMediaStoreError.pathEscapesRoot {
                throw PreviewCompositionError.mediaMissing(clipID: clip.clipID)
            } catch {
                throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID)
            }
            let source = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            let sourceVideo: AVAssetTrack
            let naturalSize: CGSize
            let preferredTransform: CGAffineTransform
            let videoRange: CMTimeRange
            let sourceAudio: AVAssetTrack?
            let audioRange: CMTimeRange?
            do {
                guard let track = try await source.loadTracks(withMediaType: .video).first else {
                    throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID)
                }
                sourceVideo = track
                (naturalSize, preferredTransform, videoRange) = try await track.load(.naturalSize, .preferredTransform, .timeRange)
                if let audio = try await source.loadTracks(withMediaType: .audio).first {
                    sourceAudio = audio
                    audioRange = try await audio.load(.timeRange)
                } else {
                    sourceAudio = nil
                    audioRange = nil
                }
            } catch let error as PreviewCompositionError {
                throw error
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID)
            }

            let wanted = CMTimeRange(start: clip.trimStart.asCMTime, duration: segment.duration)
            let video = wanted.intersection(videoRange)
            guard video.duration > .zero else { throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID) }
            do {
                try videoTrack.insertTimeRange(video, of: sourceVideo, at: CMTimeAdd(segment.start, CMTimeSubtract(video.start, wanted.start)))
            } catch {
                throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID)
            }
            if let sourceAudio, let audioRange {
                let audio = wanted.intersection(audioRange)
                if audio.duration > .zero {
                    if audioTrack == nil {
                        audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
                    }
                    // An audio track that cannot be inserted leaves the Clip silent rather than failing the
                    // whole preview; the video (the Clip's identity) is intact.
                    try? audioTrack?.insertTimeRange(audio, of: sourceAudio, at: CMTimeAdd(segment.start, CMTimeSubtract(audio.start, wanted.start)))
                }
            }

            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: segment.start, duration: segment.duration)
            instruction.backgroundColor = CGColor(gray: 0, alpha: 1)
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
            layer.setTransform(PreviewCanvasGeometry.transform(naturalSize: naturalSize, preferredTransform: preferredTransform,
                                                               canvas: canvas, framing: clip.framing), at: segment.start)
            instruction.layerInstructions = [layer]
            instructions.append(instruction)
        }

        // A video track a hair shorter than its stored duration keeps the timeline exact: the remainder is an
        // empty (black) edit instead of shifting every later Clip.
        let videoEnd = videoTrack.timeRange.end
        if CMTimeCompare(videoEnd, timeline.duration) < 0 {
            videoTrack.insertEmptyTimeRange(CMTimeRange(start: videoEnd, end: timeline.duration))
        }

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = canvas
        videoComposition.frameDuration = Self.frameDuration
        videoComposition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        videoComposition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        videoComposition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        videoComposition.instructions = instructions

        guard let asset = composition.copy() as? AVComposition,
              let immutableVideo = videoComposition.copy() as? AVVideoComposition else {
            throw PreviewCompositionError.assemblyFailed
        }
        return BuiltPreviewComposition(asset: asset, videoComposition: immutableVideo, request: request, timeline: timeline)
    }
}
