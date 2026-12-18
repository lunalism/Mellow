import AVFoundation
import CoreGraphics
import Foundation
import Observation
import QuartzCore

/// One filmstrip cell of one source: the source's identity in the import batch and the cell's slot
/// (`slot / slotsPerSecond` seconds is where the cell starts).
struct RangeThumbnailKey: Hashable, Sendable {
    let source: ImportCandidateID
    let slot: Int
}

/// Produces one small frame of a source near `time`, never outside `time - before ... time + after`, with the time of
/// the frame it actually decoded.
protocol RangeFrameGenerating: Sendable {
    func frame(from asset: AVURLAsset, at time: CMTime, before: CMTime, after: CMTime) async throws -> (image: CGImage, actualTime: CMTime)
}

struct AVRangeFrameGenerator: RangeFrameGenerating {
    func frame(from asset: AVURLAsset, at time: CMTime, before: CMTime, after: CMTime) async throws -> (image: CGImage, actualTime: CMTime) {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = RangeThumbnailStore.maximumPixelSize
        generator.requestedTimeToleranceBefore = before
        generator.requestedTimeToleranceAfter = after
        try Task.checkCancellation()
        let result = try await generator.image(at: time)
        try Task.checkCancellation()
        return (result.image, result.actualTime)
    }
}

/// ADR-058 range step filmstrip images (owner iPhone 12 report 2026-12-18: cells left blank after moving to another long
/// video, and late preview response).
///
/// The view states what it shows — one `Demand`: the source (its identity and file), the visible slots and the selected
/// range — and the store derives the work from it, so the source a request belongs to is always known when the request
/// is made (no ordering between "switch source" and "request a cell"). Images and failures are keyed by source + slot;
/// a result is stored only if its request is still the current one for that key, so nothing from another source or an
/// older request is ever shown.
///
/// Work is one queue with at most `limit` frames decoding at once (2 idle, 1 while the preview plays, 0 while the user
/// drags), slots inside the selected range first, nearest the range middle first. Slots that leave the view are dropped
/// from the queue and their decoding is cancelled. Each cell asks for its middle with a tolerance that stays inside the
/// cell; a frame returned outside the cell is not used and the cell falls back to exact extraction. A failed cell is
/// retried (`maximumAttempts`, with a short back-off) and, if it still fails, shows a placeholder — never counted as
/// loaded — and is tried again when the filmstrip next comes to rest or the source is shown again. At most `capacity`
/// images are kept (least recently used dropped).
@Observable
@MainActor
final class RangeThumbnailStore {
    struct Demand: Equatable {
        let source: ImportCandidateID
        let url: URL
        /// Source duration (seconds).
        let duration: Double
        let visibleSlots: ClosedRange<Int>
        let selected: ClosedRange<Double>
    }

    enum Activity: Equatable {
        case idle, playing, interacting

        var limit: Int {
            switch self {
            case .idle: 2
            case .playing: 1
            case .interacting: 0
            }
        }
    }

    static let capacity = 80
    static let maximumAttempts = 3
    nonisolated static let slotsPerSecond = 1.4
    /// Pixel bound of one filmstrip image (portrait; the cell fills, cropping).
    nonisolated static let maximumPixelSize = CGSize(width: 108, height: 192)

    private(set) var images: [RangeThumbnailKey: CGImage] = [:]
    /// Cells whose attempts are used up: shown as a placeholder until the next retry round.
    private(set) var failed: Set<RangeThumbnailKey> = []

    @ObservationIgnored private let generator: any RangeFrameGenerating
    @ObservationIgnored private let retryDelay: @Sendable (Int) -> Duration
    @ObservationIgnored private var demand: Demand?
    @ObservationIgnored private var asset: AVURLAsset?
    @ObservationIgnored private(set) var activity: Activity = .idle
    @ObservationIgnored private var order: [RangeThumbnailKey] = []
    @ObservationIgnored private var attempts: [RangeThumbnailKey: Int] = [:]
    @ObservationIgnored private var waitingRetry: Set<RangeThumbnailKey> = []
    @ObservationIgnored private var queue: [RangeThumbnailKey] = []
    @ObservationIgnored private var inFlight: [RangeThumbnailKey: (token: Int, task: Task<Void, Never>)] = [:]
    @ObservationIgnored private var nextToken = 0
    @ObservationIgnored private(set) var peakInFlight = 0
    /// DEBUG trace: when the current source was first demanded, and whether its first / complete view was reported.
    @ObservationIgnored private var episode: (start: CFTimeInterval, first: Bool, all: Bool)?

    init(generator: any RangeFrameGenerating = AVRangeFrameGenerator(),
         retryDelay: @escaping @Sendable (Int) -> Duration = { .milliseconds(250 * $0) }) {
        self.generator = generator
        self.retryDelay = retryDelay
    }

    // MARK: Reading

    func image(_ key: RangeThumbnailKey) -> CGImage? {
        images[key]
    }

    /// Visible cells of the current demand, and how many of them show a real frame (placeholders excluded).
    var visibleProgress: (loaded: Int, visible: Int, failed: Int) {
        guard let demand else { return (0, 0, 0) }
        let keys = Self.slots(of: demand).map { RangeThumbnailKey(source: demand.source, slot: $0) }
        return (keys.filter { images[$0] != nil }.count, keys.count, keys.filter { failed.contains($0) }.count)
    }

    var outstanding: Int { inFlight.count + queue.count }

    /// The source time a slot's cell shows, and the bounds its frame must come from.
    nonisolated static func window(slot: Int, duration: Double) -> (start: Double, target: Double, end: Double) {
        let start = Double(slot) / slotsPerSecond
        let end = min(Double(slot + 1) / slotsPerSecond, duration)
        let target = min((start + end) / 2, max(start, duration - 0.001))
        return (start, target, end)
    }

    /// The slots of `demand` that exist in its source (a view may reach past either end).
    private static func slots(of demand: Demand) -> [Int] {
        demand.visibleSlots.filter { $0 >= 0 && Double($0) / slotsPerSecond < demand.duration }
    }

    // MARK: Driving

    /// What the filmstrip shows now. A different source starts a new round for that source (its cached images stay
    /// usable; failures get a fresh round); work for slots that are no longer visible is cancelled.
    func update(_ new: Demand) {
        let switched = new.source != demand?.source || new.url != demand?.url
        guard switched || new != demand else { return }
        demand = new
        if switched {
            asset = AVURLAsset(url: new.url)
            for key in failed where key.source == new.source { attempts[key] = nil }
            failed = failed.filter { $0.source != new.source }
            episode = (CACurrentMediaTime(), false, false)
            RangePerfTrace.record("thumbDemand", ["visible": Self.slots(of: new).count, "seconds": new.duration])
        }
        reschedule()
    }

    func setActivity(_ new: Activity) {
        guard new != activity else { return }
        let cameToRest = new == .idle && activity == .interacting
        activity = new
        if cameToRest { retryFailedVisible() }
        pump()
    }

    /// The screen went away: everything is cancelled and dropped.
    func reset() {
        for (_, entry) in inFlight { entry.task.cancel() }
        inFlight.removeAll()
        queue.removeAll()
        waitingRetry.removeAll()
        attempts.removeAll()
        images.removeAll()
        failed.removeAll()
        order.removeAll()
        demand = nil
        asset = nil
        episode = nil
    }

    // MARK: Scheduling

    private func reschedule() {
        guard let demand else { return }
        let wanted = Set(Self.slots(of: demand).map { RangeThumbnailKey(source: demand.source, slot: $0) })
        for (key, entry) in inFlight where !wanted.contains(key) {
            entry.task.cancel()
            inFlight[key] = nil
            RangePerfTrace.record("thumbCancel", ["slot": key.slot, "outstanding": outstanding])
        }
        waitingRetry = waitingRetry.filter { wanted.contains($0) }
        let middle = (demand.selected.lowerBound + demand.selected.upperBound) / 2
        queue = wanted
            .filter { images[$0] == nil && !failed.contains($0) && inFlight[$0] == nil && !waitingRetry.contains($0) }
            .sorted { a, b in
                let wa = Self.window(slot: a.slot, duration: demand.duration), wb = Self.window(slot: b.slot, duration: demand.duration)
                let ina = wa.end > demand.selected.lowerBound && wa.start < demand.selected.upperBound
                let inb = wb.end > demand.selected.lowerBound && wb.start < demand.selected.upperBound
                if ina != inb { return ina }
                let da = abs(wa.target - middle), db = abs(wb.target - middle)
                return da != db ? da < db : a.slot < b.slot
            }
        for key in wanted where images[key] != nil { touch(key) }
        pump()
        reportProgress()
    }

    private func pump() {
        guard let demand, let asset else { return }
        while inFlight.count < activity.limit, !queue.isEmpty {
            let key = queue.removeFirst()
            start(key, demand: demand, asset: asset)
        }
    }

    private func start(_ key: RangeThumbnailKey, demand: Demand, asset: AVURLAsset) {
        nextToken += 1
        let token = nextToken
        let window = Self.window(slot: key.slot, duration: demand.duration)
        let generator = self.generator
        let started = CACurrentMediaTime()
        let attempt = (attempts[key] ?? 0) + 1
        RangePerfTrace.record("thumbStart", ["slot": key.slot, "attempt": attempt, "outstanding": outstanding + 1])
        let task = Task { [weak self] in
            let result: Result<(image: CGImage, actualTime: CMTime, fallback: Bool), Error>
            do {
                result = .success(try await Self.extract(generator: generator, asset: asset, window: window))
            } catch {
                result = .failure(error)
            }
            self?.finish(key, token: token, result: result, started: started)
        }
        inFlight[key] = (token, task)
        peakInFlight = max(peakInFlight, inFlight.count)
    }

    /// The cell's middle within the cell's own bounds; a frame outside the cell (should not happen, but decoders round)
    /// is replaced by an exact extraction of the middle.
    nonisolated static func extract(generator: any RangeFrameGenerating, asset: AVURLAsset,
                                            window: (start: Double, target: Double, end: Double))
        async throws -> (image: CGImage, actualTime: CMTime, fallback: Bool) {
        let target = CMTime(seconds: window.target, preferredTimescale: 600)
        let before = CMTime(seconds: max(0, window.target - window.start), preferredTimescale: 600)
        let after = CMTime(seconds: max(0, window.end - window.target), preferredTimescale: 600)
        let first = try await generator.frame(from: asset, at: target, before: before, after: after)
        if Self.isInside(first.actualTime, window) { return (first.image, first.actualTime, false) }
        let exact = try await generator.frame(from: asset, at: target, before: .zero, after: .zero)
        return (exact.image, exact.actualTime, true)
    }

    /// Inside the cell, allowing one 1/600 s rounding step at either edge.
    nonisolated static func isInside(_ time: CMTime, _ window: (start: Double, target: Double, end: Double)) -> Bool {
        guard time.isNumeric else { return false }
        let seconds = time.seconds, slack = 1.0 / 600
        return seconds >= window.start - slack && seconds <= window.end + slack
    }

    private func finish(_ key: RangeThumbnailKey, token: Int, result: Result<(image: CGImage, actualTime: CMTime, fallback: Bool), Error>,
                        started: CFTimeInterval) {
        let elapsed = (CACurrentMediaTime() - started) * 1000
        guard inFlight[key]?.token == token else {
            // Cancelled or superseded (another source, or the cell left the view): never stored.
            RangePerfTrace.record("thumbStale", ["slot": key.slot, "ms": elapsed])
            return
        }
        inFlight[key] = nil
        switch result {
        case .success(let frame):
            attempts[key] = nil
            images[key] = frame.image
            touch(key)
            while order.count > Self.capacity {
                let dropped = order.removeFirst()
                images[dropped] = nil
            }
            RangePerfTrace.record("thumbDone", ["slot": key.slot, "ms": elapsed, "fallback": frame.fallback,
                                                "offset": frame.actualTime.seconds - Self.window(slot: key.slot, duration: demand?.duration ?? 0).target,
                                                "outstanding": outstanding])
        case .failure(let error):
            if error is CancellationError {
                RangePerfTrace.record("thumbCancel", ["slot": key.slot, "ms": elapsed, "outstanding": outstanding])
            } else {
                let attempt = (attempts[key] ?? 0) + 1
                attempts[key] = attempt
                let code = (error as NSError).code
                RangePerfTrace.record("thumbFail", ["slot": key.slot, "ms": elapsed, "attempt": attempt, "code": code,
                                                    "domain": (error as NSError).domain])
                if attempt < Self.maximumAttempts {
                    scheduleRetry(key, attempt: attempt)
                } else {
                    failed.insert(key)
                }
            }
        }
        pump()
        reportProgress()
    }

    private func scheduleRetry(_ key: RangeThumbnailKey, attempt: Int) {
        waitingRetry.insert(key)
        let delay = retryDelay(attempt)
        Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, self.waitingRetry.remove(key) != nil else { return }
            RangePerfTrace.record("thumbRetry", ["slot": key.slot, "attempt": attempt + 1])
            self.reschedule()
        }
    }

    /// The filmstrip came to rest: visible cells that used up their attempts get one more round.
    private func retryFailedVisible() {
        guard let demand else { return }
        let visible = failed.filter { $0.source == demand.source && demand.visibleSlots.contains($0.slot) }
        guard !visible.isEmpty else { return }
        for key in visible {
            failed.remove(key)
            attempts[key] = nil
        }
        reschedule()
    }

    private func touch(_ key: RangeThumbnailKey) {
        order.removeAll { $0 == key }
        order.append(key)
    }

    private func reportProgress() {
        guard RangePerfTrace.isEnabled, let episode else { return }
        let progress = visibleProgress
        if !episode.first, progress.loaded > 0 {
            self.episode?.first = true
            RangePerfTrace.record("thumbFirstVisible", ["ms": (CACurrentMediaTime() - episode.start) * 1000])
        }
        if !episode.all, progress.visible > 0, progress.loaded == progress.visible {
            self.episode?.all = true
            RangePerfTrace.record("thumbAllVisible", ["ms": (CACurrentMediaTime() - episode.start) * 1000, "visible": progress.visible])
        }
    }
}
