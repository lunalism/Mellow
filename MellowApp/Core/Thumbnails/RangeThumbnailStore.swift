import AVFoundation
import CoreGraphics
import Foundation
import Observation
import QuartzCore

/// ADR-058 range step filmstrip images: small frames of the current source, generated asynchronously only for the slots
/// the filmstrip shows (each request belongs to a visible cell and is cancelled with it), never the whole source at
/// once, and at most `capacity` kept (least recently used dropped). A new source drops every image of the previous one;
/// a late image of a previous source is never stored.
@Observable
@MainActor
final class RangeThumbnailStore {
    static let capacity = 80
    /// Pixel bound of one filmstrip image (portrait; the cell fills, cropping).
    nonisolated static let maximumPixelSize = CGSize(width: 108, height: 192)

    private(set) var images: [Int: CGImage] = [:]
    @ObservationIgnored private var order: [Int] = []
    @ObservationIgnored private var asset: AVURLAsset?
    @ObservationIgnored private(set) var sourceURL: URL?
    @ObservationIgnored private var generation = 0

    /// Switches to `url` (no-op for the current source).
    func use(_ url: URL) {
        guard url != sourceURL else { return }
        reset()
        sourceURL = url
        asset = AVURLAsset(url: url)
    }

    func reset() {
        generation += 1
        images.removeAll()
        order.removeAll()
        asset = nil
        sourceURL = nil
    }

    /// Loads slot `slot` (shown at `seconds`) unless it is cached. Cancelled with the calling task.
    func load(slot: Int, at seconds: Double) async {
        if images[slot] != nil {
            RangePerfTrace.record("thumbCacheHit", ["slot": slot])
            touch(slot)
            return
        }
        guard let asset else {
            RangePerfTrace.record("thumbNoSource", ["slot": slot])
            return
        }
        let generation = self.generation
        // A short pause first: a fast swipe cancels cells that only flashed by before any decoding starts.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled, generation == self.generation else {
            RangePerfTrace.record(Task.isCancelled ? "thumbCancel" : "thumbStale", ["slot": slot])
            return
        }
        let started = CACurrentMediaTime()
        RangePerfTrace.record("thumbStart", ["slot": slot])
        let image = await Self.generate(asset, at: seconds)
        guard let image, !Task.isCancelled, generation == self.generation else {
            RangePerfTrace.record(image == nil ? "thumbFail" : (Task.isCancelled ? "thumbCancel" : "thumbStale"),
                                  ["slot": slot, "ms": (CACurrentMediaTime() - started) * 1000])
            return
        }
        RangePerfTrace.record("thumbDone", ["slot": slot, "ms": (CACurrentMediaTime() - started) * 1000, "cached": images.count + 1])
        images[slot] = image
        touch(slot)
        while order.count > Self.capacity {
            images[order.removeFirst()] = nil
        }
    }

    private func touch(_ slot: Int) {
        order.removeAll { $0 == slot }
        order.append(slot)
    }

    private nonisolated static func generate(_ asset: AVURLAsset, at seconds: Double) async -> CGImage? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumPixelSize
        // Orientation, not a frame-exact readout: a nearby decoded frame keeps long 4K sources fast.
        let tolerance = CMTime(value: 1, timescale: 4)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        return try? await generator.image(at: CMTime(seconds: max(0, seconds), preferredTimescale: 600)).image
    }
}
