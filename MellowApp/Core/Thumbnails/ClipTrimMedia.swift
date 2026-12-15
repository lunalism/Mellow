import AVFoundation
import CoreGraphics
import Foundation

/// What the Trim screen reads from a Clip's committed working media (Phase 7): its frame duration (the Trim grid)
/// and a few filmstrip frames across the accepted editable range. Read-only: nothing is written, copied or
/// re-encoded, and nothing here touches Project metadata. Implementations work off the Main Actor.
protocol ClipTrimMediaProviding: Sendable {
    func frameDuration(for clip: VlogClip) async throws -> MediaTime
    /// `count` frames at the centres of `count` equal spans of `0 ..< end`, in order.
    func filmstrip(for clip: VlogClip, through end: MediaTime, count: Int, maximumPixelSize: ClipThumbnailPixelSize) async throws -> [CGImage]
}

enum ClipTrimMediaError: Error, Equatable {
    case mediaUnavailable
    case noVideoTrack
    case generationFailed
}

/// The times the filmstrip samples: the centre of each of `count` equal spans of `0 ..< end`.
enum ClipFilmstripRule {
    static func times(through end: MediaTime, count: Int) -> [CMTime] {
        guard count > 0, end > .zero else { return [] }
        let total = end.asCMTime
        return (0..<count).map { index in
            CMTimeMultiplyByRatio(total, multiplier: Int32(2 * index + 1), divisor: Int32(2 * count))
        }
    }
}

/// Production Trim media through `AVURLAsset` / `AVAssetImageGenerator` over the read-only resolver boundary.
struct AVClipTrimMediaProvider: ClipTrimMediaProviding {
    let resolver: any ProjectMediaURLResolving

    func frameDuration(for clip: VlogClip) async throws -> MediaTime {
        let track = try await videoTrack(for: clip)
        let (minimum, rate): (CMTime, Float)
        do { (minimum, rate) = try await track.load(.minFrameDuration, .nominalFrameRate) } catch { throw ClipTrimMediaError.noVideoTrack }
        let minimumTime = minimum.isNumeric && minimum.value > 0 && minimum.timescale > 0
            ? try? MediaTime(value: minimum.value, timescale: minimum.timescale) : nil
        return ClipTrimPolicy.frameDuration(minFrameDuration: minimumTime, nominalFrameRate: rate)
    }

    func filmstrip(for clip: VlogClip, through end: MediaTime, count: Int, maximumPixelSize: ClipThumbnailPixelSize) async throws -> [CGImage] {
        let asset = try await self.asset(for: clip)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumPixelSize.cgSize
        // A filmstrip is orientation, not a frame-exact readout: nearby decoded frames are fine.
        let tolerance = CMTime(value: 1, timescale: 10)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        var images: [CGImage] = []
        for time in ClipFilmstripRule.times(through: end, count: count) {
            try Task.checkCancellation()
            do { images.append(try await generator.image(at: time).image) } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw ClipTrimMediaError.generationFailed
            }
        }
        return images
    }

    private func asset(for clip: VlogClip) async throws -> AVURLAsset {
        do {
            return AVURLAsset(url: try await resolver.committedMediaURL(for: clip.mediaRelativePath))
        } catch {
            throw ClipTrimMediaError.mediaUnavailable
        }
    }

    private func videoTrack(for clip: VlogClip) async throws -> AVAssetTrack {
        let asset = try await self.asset(for: clip)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else { throw ClipTrimMediaError.noVideoTrack }
        return track
    }
}

#if DEBUG
/// UI-test Trim media for seeded Clips without files: a 30 fps grid and plain grey filmstrip frames (lighter per
/// frame, so frames are distinguishable). Never Release, never on a route with real media.
struct SyntheticClipTrimMediaProvider: ClipTrimMediaProviding {
    var frameDuration = try! MediaTime(value: 1, timescale: 30)

    func frameDuration(for clip: VlogClip) async throws -> MediaTime { frameDuration }

    func filmstrip(for clip: VlogClip, through end: MediaTime, count: Int, maximumPixelSize: ClipThumbnailPixelSize) async throws -> [CGImage] {
        (0..<max(0, count)).compactMap { index in
            let grey = 0.25 + 0.5 * Double(index) / Double(max(1, count - 1))
            let context = CGContext(data: nil, width: 8, height: 14, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            context?.setFillColor(CGColor(gray: grey, alpha: 1))
            context?.fill(CGRect(x: 0, y: 0, width: 8, height: 14))
            return context?.makeImage()
        }
    }
}
#endif
