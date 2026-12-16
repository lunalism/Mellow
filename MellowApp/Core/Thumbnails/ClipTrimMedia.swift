import AVFoundation
import CoreGraphics
import Foundation

/// What the edit mode reads from a Clip's committed working media (Phase 7): its frame duration (the Trim grid), a
/// few filmstrip frames across the accepted editable range, and — for Framing — the oriented presentation size and
/// the whole oriented frame at a time. Read-only: nothing is written, copied or re-encoded, and nothing here touches
/// Project metadata. Implementations work off the Main Actor.
protocol ClipTrimMediaProviding: Sendable {
    func frameDuration(for clip: VlogClip) async throws -> MediaTime
    /// `count` frames at the centres of `count` equal spans of `0 ..< end`, in order.
    func filmstrip(for clip: VlogClip, through end: MediaTime, count: Int, maximumPixelSize: ClipThumbnailPixelSize) async throws -> [CGImage]
    /// The preferred-transform (display) size of the video track, in pixels: the space a `ClipFraming` lives in.
    func presentationSize(for clip: VlogClip) async throws -> CGSize
    /// The whole oriented frame at `time` (Clip media time), uncropped, at most `maximumPixelSize`.
    func frame(for clip: VlogClip, at time: CMTime, maximumPixelSize: ClipThumbnailPixelSize) async throws -> CGImage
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

    func presentationSize(for clip: VlogClip) async throws -> CGSize {
        let track = try await videoTrack(for: clip)
        let (natural, transform): (CGSize, CGAffineTransform)
        do { (natural, transform) = try await track.load(.naturalSize, .preferredTransform) } catch { throw ClipTrimMediaError.noVideoTrack }
        let presented = CGRect(origin: .zero, size: natural).applying(transform)
        let size = CGSize(width: abs(presented.width), height: abs(presented.height))
        guard size.width > 0, size.height > 0 else { throw ClipTrimMediaError.noVideoTrack }
        return size
    }

    func frame(for clip: VlogClip, at time: CMTime, maximumPixelSize: ClipThumbnailPixelSize) async throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: try await asset(for: clip))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumPixelSize.cgSize
        // The paused frame under the crop: the decoded frame at (or just before) the playhead.
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 30)
        generator.requestedTimeToleranceAfter = .zero
        do { return try await generator.image(at: time).image } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ClipTrimMediaError.generationFailed
        }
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
/// Framing: a 1080 × 1920 presentation (or 1080 × 1440 under `-uiTestFramingSource=3x4`) whose frame carries
/// distinguishable edges, corners and a centre marker.
struct SyntheticClipTrimMediaProvider: ClipTrimMediaProviding {
    var frameDuration = try! MediaTime(value: 1, timescale: 30)
    var presentationSize = ProcessInfo.processInfo.arguments.contains("-uiTestFramingSource=3x4")
        ? CGSize(width: 1080, height: 1440) : CGSize(width: 1080, height: 1920)

    func presentationSize(for clip: VlogClip) async throws -> CGSize { presentationSize }

    func frame(for clip: VlogClip, at time: CMTime, maximumPixelSize: ClipThumbnailPixelSize) async throws -> CGImage {
        guard let image = SyntheticFramingFrame.image(size: presentationSize, maximumPixelSize: maximumPixelSize) else {
            throw ClipTrimMediaError.generationFailed
        }
        return image
    }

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

/// A synthetic oriented frame: dark grey field, a coloured band on each edge (top red, bottom blue, leading green,
/// trailing yellow), white corner squares and a white centre cross — so a crop's geometry is visible.
enum SyntheticFramingFrame {
    static func image(size: CGSize, maximumPixelSize: ClipThumbnailPixelSize) -> CGImage? {
        let scale = min(1, CGFloat(maximumPixelSize.width) / size.width, CGFloat(maximumPixelSize.height) / size.height)
        let width = max(1, Int((size.width * scale).rounded())), height = max(1, Int((size.height * scale).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let w = CGFloat(width), h = CGFloat(height), band = max(2, w * 0.04)
        // CoreGraphics is y-up: "top" is the high y.
        context.setFillColor(CGColor(gray: 0.3, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        context.setFillColor(CGColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 1)); context.fill(CGRect(x: 0, y: h - band, width: w, height: band))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.95, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: w, height: band))
        context.setFillColor(CGColor(red: 0.2, green: 0.8, blue: 0.3, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: band, height: h))
        context.setFillColor(CGColor(red: 0.95, green: 0.85, blue: 0.2, alpha: 1)); context.fill(CGRect(x: w - band, y: 0, width: band, height: h))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        for (x, y) in [(0, 0), (w - 2 * band, 0), (0, h - 2 * band), (w - 2 * band, h - 2 * band)] {
            context.fill(CGRect(x: x, y: y, width: 2 * band, height: 2 * band))
        }
        context.fill(CGRect(x: w / 2 - band / 4, y: h / 2 - 2 * band, width: band / 2, height: 4 * band))
        context.fill(CGRect(x: w / 2 - 2 * band, y: h / 2 - band / 4, width: 4 * band, height: band / 2))
        return context.makeImage()
    }
}
#endif
