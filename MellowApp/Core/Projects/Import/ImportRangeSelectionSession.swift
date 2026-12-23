import Foundation
import Observation

/// ADR-058: the range step of one import operation (Select Clips, Editor Add, unavailable-Clip Replace).
///
/// It runs between preflight and the attempt, only when the Accepted Set holds sources longer than 5.0 s, and asks
/// about those sources only, in selection order (`긴 영상 k / n`). Each starts at its first `min(5 s, duration)`; the
/// user moves or resizes the range (1.0–5.0 s, fractional seconds) and confirms with `다음` / `완료`. `이전` returns to
/// the previous long source with its draft kept; `건너뛰기` (multi-item batches only) drops the current source;
/// `취소` drops the whole batch. Nothing is imported before the final `완료`, and nothing is imported after `취소`.
///
/// Gesture values are seconds (`Double`); the confirmed range is converted once into exact media time
/// (`segment(start:end:in:)`).
@Observable
@MainActor
final class ImportRangeSelectionSession: Identifiable {
    enum Outcome: Equatable {
        /// The whole batch is dropped (no Clip from any item of it).
        case cancelled
        /// The chosen range per long source; a skipped source has no entry.
        case confirmed([ImportCandidateID: ImportSourceSegment])
    }

    enum Edge: Equatable { case start, end }

    /// One long source's working draft, in source seconds.
    struct Draft: Equatable {
        var start: Double
        var end: Double
        /// The frame shown in the preview and the playhead on the filmstrip.
        var playhead: Double
        var duration: Double { end - start }
    }

    static let minimumSeconds = 1.0
    static let maximumSeconds = ImportPreflightPolicy.rangeSelectionMaximumDuration.seconds
    /// Shown for the end handle: the last frame before the end.
    static let endFrameOffset = 1.0 / 30

    nonisolated let id = UUID()
    let items: [ImportAcceptedItem]
    /// `건너뛰기` exists in a multi-item selection (Select Clips / Editor Add with more than one chosen video), never for
    /// a single video or Replace, where `취소` is the only way out.
    let allowsSkip: Bool
    private(set) var index = 0
    private(set) var drafts: [Draft]
    private(set) var skipped: Set<Int> = []
    private(set) var outcome: Outcome?
    @ObservationIgnored private var waiters: [CheckedContinuation<Outcome, Never>] = []

    init(items: [ImportAcceptedItem], allowsSkip: Bool) {
        precondition(!items.isEmpty, "a range session needs at least one long source")
        self.items = items
        self.allowsSkip = allowsSkip
        drafts = items.map { item in
            let d = item.fullSourceDuration.seconds
            return Draft(start: 0, end: min(Self.maximumSeconds, d), playhead: 0)
        }
    }

    var current: ImportAcceptedItem { items[index] }
    var draft: Draft { drafts[index] }
    /// The current source's whole duration (seconds).
    var sourceSeconds: Double { current.fullSourceDuration.seconds }
    var count: Int { items.count }
    var isLast: Bool { index == items.count - 1 }
    var canGoBack: Bool { index > 0 }

    // MARK: Editing (the prototype's shift / stretch / overview rules)

    /// Moves the range so it starts at `start`, keeping its length, inside the source.
    func shift(toStart start: Double) {
        guard outcome == nil, start.isFinite else { return }
        var d = drafts[index]
        let span = d.duration
        d.start = Self.clamp(start, 0, sourceSeconds - span)
        d.end = min(d.start + span, sourceSeconds)
        d.playhead = d.start
        drafts[index] = d
    }

    /// Centres the range on `time` (overview tap / drag).
    func center(at time: Double) { shift(toStart: time - draft.duration / 2) }

    /// Resizes from one edge: the start stays within `[end − 5, end − 1]` (and ≥ 0); the end within
    /// `[start + 1, min(start + 5, duration)]`. The playhead shows the moved edge.
    func stretch(_ edge: Edge, to time: Double) {
        guard outcome == nil, time.isFinite else { return }
        var d = drafts[index]
        switch edge {
        case .start:
            d.start = Self.clamp(time, max(0, d.end - Self.maximumSeconds), d.end - Self.minimumSeconds)
            d.playhead = d.start
        case .end:
            d.end = Self.clamp(time, d.start + Self.minimumSeconds, min(d.start + Self.maximumSeconds, sourceSeconds))
            d.playhead = max(d.start, d.end - Self.endFrameOffset)
        }
        drafts[index] = d
    }

    /// The preview's playhead (playback / drag), kept inside the range.
    func setPlayhead(_ time: Double) {
        guard outcome == nil, time.isFinite else { return }
        drafts[index].playhead = Self.clamp(time, draft.start, draft.end)
    }

    // MARK: Navigation

    /// `다음` / `완료`: keeps the current range (un-skipping it if it was skipped earlier) and moves on.
    func confirmCurrent() {
        guard outcome == nil else { return }
        skipped.remove(index)
        advance()
    }

    /// `건너뛰기`: the current source is not imported.
    func skipCurrent() {
        guard outcome == nil, allowsSkip else { return }
        skipped.insert(index)
        advance()
    }

    /// `이전`: back to the previous long source with its draft as it was.
    func goBack() {
        guard outcome == nil, canGoBack else { return }
        index -= 1
        drafts[index].playhead = drafts[index].start
    }

    /// `취소`, or the originating route went away.
    func cancel() { finish(.cancelled) }

    /// Waits for `완료` on the last source or `취소`.
    func result() async -> Outcome {
        if let outcome { return outcome }
        return await withCheckedContinuation { waiters.append($0) }
    }

    private func advance() {
        if index < items.count - 1 {
            index += 1
            drafts[index].playhead = drafts[index].start
            return
        }
        var ranges: [ImportCandidateID: ImportSourceSegment] = [:]
        for (position, item) in items.enumerated() where !skipped.contains(position) {
            let d = drafts[position]
            guard let segment = Self.segment(start: d.start, end: d.end, in: item.fullSourceDuration) else {
                // Never expected (the draft rules keep the bounds); an unusable range drops the batch rather than
                // importing something the user did not choose.
                finish(.cancelled)
                return
            }
            ranges[item.candidate.id] = segment
        }
        finish(.confirmed(ranges))
    }

    private func finish(_ value: Outcome) {
        guard outcome == nil else { return }
        outcome = value
        let pending = waiters
        waiters.removeAll()
        for waiter in pending { waiter.resume(returning: value) }
    }

    // MARK: Exact conversion

    /// Media-time ticks per second of a chosen range (1/600 s: finer than any supported frame).
    static let timescale: Int32 = 600

    /// The exact range for a draft: the start and the length rounded to 1/600 s, the length kept within 1.0–5.0 s;
    /// a range at (or within half a tick of) the source end ends exactly at the source end; never beyond it.
    static func segment(start: Double, end: Double, in source: MediaTime) -> ImportSourceSegment? {
        guard start.isFinite, end.isFinite else { return nil }
        let scale = Double(timescale)
        let minimumTicks = Int64(minimumSeconds * scale), maximumTicks = Int64(maximumSeconds * scale)
        let lengthTicks = min(max(Int64(((end - start) * scale).rounded()), minimumTicks), maximumTicks)
        guard let length = try? MediaTime(value: lengthTicks, timescale: timescale) else { return nil }
        var first = try? MediaTime(value: max(0, Int64((start * scale).rounded())), timescale: timescale)
        let atEnd = end >= source.seconds - 0.5 / scale
        if atEnd || (first.map { source < $0 + length } ?? true) { first = source - length }
        guard let first else { return nil }
        return try? ImportSourceSegment(start: first, duration: length, within: source)
    }

    static func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double { max(low, min(high, value)) }
}

/// Applies a range step's outcome to the Accepted Set (ADR-058).
enum ImportRangeResolution {
    /// `kept`: the accepted items in their selection order, long sources restricted to their chosen range;
    /// `dropped`: skipped long sources. nil after `취소`.
    static func apply(_ outcome: ImportRangeSelectionSession.Outcome, to accepted: [ImportAcceptedItem])
        -> (kept: [ImportAcceptedItem], dropped: [ImportAcceptedItem])? {
        guard case .confirmed(let ranges) = outcome else { return nil }
        var kept: [ImportAcceptedItem] = [], dropped: [ImportAcceptedItem] = []
        for item in accepted {
            guard item.requiresRangeSelection else {
                kept.append(item)
                continue
            }
            if let range = ranges[item.candidate.id], let selected = try? item.selecting(range) { kept.append(selected) } else { dropped.append(item) }
        }
        return (kept, dropped)
    }
}
