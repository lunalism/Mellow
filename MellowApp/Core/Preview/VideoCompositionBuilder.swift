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
    /// ADR-057: Clip sound and music tracks plus what the live audio mix is computed from.
    var audio: PreviewAudioLayout = .empty

    /// The audio mix for `levels` (nil = unprocessed Clip audio).
    func audioMix(levels: PreviewAudioLevels) -> AVAudioMix? { audio.audioMix(levels: levels) }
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
    /// Export strict mode (ADR-060): a Clip's audio track exists but could not be laid into the composition.
    case clipAudioUnavailable(clipID: UUID)
    /// Export strict mode (ADR-060): the chosen music is missing or unreadable.
    case musicUnavailable
    /// Export strict mode (ADR-060): the Clip's video is more than one frame shorter than its segment, which the
    /// tolerant build would fill with black.
    case clipVideoIncomplete(clipID: UUID)
}

protocol PreviewCompositionBuilding: Sendable {
    func build(_ request: PreviewCompositionRequest) async throws -> BuiltPreviewComposition
}

/// Shared `VideoCompositionBuilder` (ADR-013): Clip order, effective trim, source display transform,
/// Fill + Crop / framing on the 1080p Project canvas, 30 fps project timing, the shared SDR Rec.709
/// interpretation and the Clips' own audio. Direct concatenation — no transitions, no video fades. A Clip without
/// an audio track is silent for its span. ADR-057: when the request names a bundled music track, it is laid under the
/// whole timeline on two alternating layers (`MusicTimeline`); its fades and the volumes are applied by the audio mix
/// (`PreviewAudioLayout.audioMix`), so a volume change never rebuilds the composition.
///
/// Front-camera Clips are already mirrored in their committed file (the capture connection records them
/// mirrored), so nothing is mirrored again here.
struct VideoCompositionBuilder: PreviewCompositionBuilding {
    /// ADR-013 project timing.
    static let frameDuration = CMTime(value: 1, timescale: 30)

    let resolver: any ProjectMediaURLResolving
    var musicResolver: any BundledMusicResolving = BundleMusicResolver()
    var peaks: ClipAudioPeakCache = .shared
    /// ADR-060 Export strict mode: anything the tolerant preview build would silently leave out (a Clip's sound, the
    /// chosen music, video replaced by black) fails the build with a typed error instead. Preview keeps `false`.
    var isStrict = false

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
        var clipAudio: [(clip: PreviewSourceClip, url: URL, hasAudio: Bool)] = []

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

            clipAudio.append((clip, url, sourceAudio != nil))
            let wanted = CMTimeRange(start: clip.trimStart.asCMTime, duration: segment.duration)
            let video = wanted.intersection(videoRange)
            guard video.duration > .zero else { throw PreviewCompositionError.mediaUnreadable(clipID: clip.clipID) }
            if isStrict, CMTimeCompare(CMTimeSubtract(wanted.duration, video.duration), Self.frameDuration) > 0 {
                throw PreviewCompositionError.clipVideoIncomplete(clipID: clip.clipID)
            }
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
                    // whole preview; the video (the Clip's identity) is intact. Export (strict) fails instead.
                    let inserted: Void? = try? audioTrack?.insertTimeRange(audio, of: sourceAudio, at: CMTimeAdd(segment.start, CMTimeSubtract(audio.start, wanted.start)))
                    if isStrict, inserted == nil { throw PreviewCompositionError.clipAudioUnavailable(clipID: clip.clipID) }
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

        var audio = await layAudio(request: request, composition: composition, timeline: timeline,
                                   clipTrackID: audioTrack?.trackID, clipAudio: clipAudio)
        if isStrict, audio.isMusicUnavailable { throw PreviewCompositionError.musicUnavailable }
        audio.fadesAtProjectEnd = request.fadesAtProjectEnd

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
        return BuiltPreviewComposition(asset: asset, videoComposition: immutableVideo, request: request, timeline: timeline, audio: audio)
    }

    /// ADR-057: the music layers (when requested and readable) and the mix inputs. Clip peaks are measured only when
    /// music is laid (the headroom bound needs them); a missing or unreadable music file leaves the preview playing
    /// without music rather than failing it.
    private func layAudio(request: PreviewCompositionRequest, composition: AVMutableComposition, timeline: PreviewTimeline,
                          clipTrackID: CMPersistentTrackID?, clipAudio: [(clip: PreviewSourceClip, url: URL, hasAudio: Bool)]) async -> PreviewAudioLayout {
        let silent = Set(clipAudio.filter { !$0.hasAudio }.map(\.clip.clipID))
        func segments(peaks: [UUID: Float]) -> [ProjectAudioMixPlan.Segment] {
            zip(timeline.segments, clipAudio).map { segment, entry in
                ProjectAudioMixPlan.Segment(clipID: segment.clipID, start: segment.start.seconds, duration: segment.duration.seconds,
                                            peak: entry.hasAudio ? (peaks[entry.clip.clipID] ?? 1) : 0)
            }
        }
        guard let trackID = request.musicTrackID else {
            return PreviewAudioLayout(clipTrackID: clipTrackID, musicTrackIDs: [], segments: segments(peaks: [:]), clipsWithoutAudio: silent,
                                      musicTrackID: nil, musicTimeline: nil, musicPeak: 0, isMusicUnavailable: false)
        }
        let unavailable = PreviewAudioLayout(clipTrackID: clipTrackID, musicTrackIDs: [], segments: segments(peaks: [:]), clipsWithoutAudio: silent,
                                             musicTrackID: trackID, musicTimeline: nil, musicPeak: 0, isMusicUnavailable: true)
        guard let track = BundledMusicCatalog.track(id: trackID), let url = musicResolver.url(for: trackID) else { return unavailable }
        let source = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let sourceTrack = try? await source.loadTracks(withMediaType: .audio).first,
              let sourceRange = try? await sourceTrack.load(.timeRange), sourceRange.duration > .zero else { return unavailable }
        let musicTimeline = MusicTimeline(projectDuration: timeline.duration.seconds, trackDuration: sourceRange.duration.seconds)
        var layers: [AVMutableCompositionTrack] = []
        for placement in musicTimeline.placements {
            while layers.count <= placement.layer {
                guard let layer = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    return unavailable
                }
                layers.append(layer)
            }
            let layer = layers[placement.layer]
            let at = CMTime(seconds: placement.start, preferredTimescale: 48_000)
            // The project end bounds the last repetition exactly (never past the video).
            let end = CMTimeMinimum(CMTimeAdd(at, sourceRange.duration), timeline.duration)
            guard CMTimeCompare(end, at) > 0 else { continue }
            let layerEnd = layer.timeRange.end
            if CMTimeCompare(at, layerEnd) > 0 {
                layer.insertEmptyTimeRange(CMTimeRange(start: layerEnd, end: at))
            }
            do {
                try layer.insertTimeRange(CMTimeRange(start: sourceRange.start, duration: CMTimeSubtract(end, at)), of: sourceTrack, at: at)
            } catch {
                for layer in layers { composition.removeTrack(layer) }
                return unavailable
            }
        }
        var clipPeaks: [UUID: Float] = [:]
        for entry in clipAudio where entry.hasAudio {
            clipPeaks[entry.clip.clipID] = await peaks.peak(of: entry.url, key: entry.clip.mediaRelativePath.value)
        }
        return PreviewAudioLayout(clipTrackID: clipTrackID, musicTrackIDs: layers.map(\.trackID), segments: segments(peaks: clipPeaks),
                                  clipsWithoutAudio: silent, musicTrackID: trackID, musicTimeline: musicTimeline,
                                  musicPeak: track.peakAmplitude, isMusicUnavailable: false)
    }
}
