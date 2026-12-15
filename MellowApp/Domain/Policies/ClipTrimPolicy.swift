import Foundation

/// The Trim grid of one Clip (Phase 7, owner decisions 2026-12-15): handles move on the Clip's own frame boundaries
/// (`k × frameDuration`, exact `MediaTime`), the end handle may also rest exactly on the accepted editable end when
/// that end falls between frames, and the selection is never shorter than `ClipTrimPolicy.minimumDuration`.
/// Pure values; every result is a grid point (or the editable end), never a floating-point time.
struct ClipTrimGrid: Equatable, Sendable {
    /// Duration of one frame of the Clip's working media.
    let frameDuration: MediaTime
    /// The Clip's original accepted editable end (`VlogClip.acceptedEditableEnd`).
    let editableEnd: MediaTime

    init(frameDuration: MediaTime, editableEnd: MediaTime) throws {
        guard frameDuration > .zero, editableEnd > .zero else { throw DomainValidationError.invalidClipDuration }
        self.frameDuration = frameDuration
        self.editableEnd = editableEnd
    }

    /// Every position a handle may take, ascending: the frame boundaries from zero up to the editable end, plus the
    /// editable end itself when it is not a frame boundary.
    var positions: [MediaTime] {
        var result: [MediaTime] = []
        var index: Int64 = 0
        while true {
            let time = frameDuration.multiplied(by: index)
            guard time <= editableEnd else { break }
            result.append(time)
            index += 1
        }
        if let last = result.last, !last.isSameTime(as: editableEnd) { result.append(editableEnd) }
        return result
    }

    /// True when the accepted range is long enough to hold the minimum selection at all.
    var canTrim: Bool {
        positions.count > 1 && ClipTrimPolicy.minimumDuration <= editableEnd
    }
}

enum ClipTrimPolicy {
    /// Shortest selection (owner decision 2026-12-15): 0.1 s; on a frame grid the shortest selection is the first
    /// grid distance that reaches it (30 fps: 3 frames = 0.1 s, 24 fps: 3 frames = 0.125 s).
    static let minimumDuration = try! MediaTime(value: 1, timescale: 10)

    /// The Clip's frame duration from its working media's video track (the ADR-048 cadence facts): the minimum
    /// frame duration when positive, else `1 / nominalFrameRate` when finite and positive, else 1/30 s.
    static func frameDuration(minFrameDuration: MediaTime?, nominalFrameRate: Float?) -> MediaTime {
        if let minFrameDuration, minFrameDuration > .zero { return minFrameDuration }
        if let rate = nominalFrameRate, rate.isFinite, rate > 0 {
            // Typical camera / normalized rates are whole numbers; a fractional one keeps a fine exact timescale.
            let scaled = (Double(rate) * 1000).rounded()
            if scaled > 0, scaled <= Double(Int32.max) {
                return try! MediaTime(value: 1000, timescale: Int32(scaled))
            }
        }
        return try! MediaTime(value: 1, timescale: 30)
    }

    /// The start handle moved toward `seconds`: the nearest grid position that keeps at least the minimum
    /// selection before `end` (and the start at or after zero).
    static func start(near seconds: Double, end: MediaTime, grid: ClipTrimGrid) -> MediaTime? {
        let allowed = grid.positions.filter { minimumDuration <= end - $0 && $0 <= end }
        return nearest(to: seconds, in: allowed)
    }

    /// The end handle moved toward `seconds`: the nearest grid position (or the editable end) that keeps at least the
    /// minimum selection after `start` and at most the 5-second Clip maximum.
    static func end(near seconds: Double, start: MediaTime, grid: ClipTrimGrid) -> MediaTime? {
        let allowed = grid.positions.filter { $0 > start && minimumDuration <= $0 - start && $0 - start <= ClipPolicy.maximumDuration }
        return nearest(to: seconds, in: allowed)
    }

    /// One accessibility adjustment step: the grid distance that first reaches 0.1 s (3 frames at 30 fps).
    static func adjustmentStep(for grid: ClipTrimGrid) -> Double {
        let frames = max(1, (minimumDuration.seconds / grid.frameDuration.seconds - 1e-9).rounded(.up))
        return frames * grid.frameDuration.seconds
    }

    private static func nearest(to seconds: Double, in candidates: [MediaTime]) -> MediaTime? {
        guard seconds.isFinite else { return candidates.first }
        // Ties go to the earlier position, so the result is deterministic.
        return candidates.min { abs($0.seconds - seconds) < abs($1.seconds - seconds) }
    }
}

/// Exact values of a Trim selection and the one-decimal text shown for them (owner decision: 0.1 s display).
struct ClipTrimSelection: Equatable, Sendable {
    let start: MediaTime
    let end: MediaTime

    var duration: MediaTime { end - start }

    /// Same range as `other`, whatever the time representation.
    func isSameRange(as other: ClipTrimSelection) -> Bool {
        start.isSameTime(as: other.start) && end.isSameTime(as: other.end)
    }
}
