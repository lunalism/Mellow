enum ClipPolicy {
    /// ADR-029 (amended 2026-12-23): every clip from any source satisfies `0 < effectiveClipDuration <= 5.2 seconds`.
    /// The one shared ceiling for camera acceptance, whole-video Photos import and domain validation; the 5.0 s
    /// range-selection length is a separate constant (`ImportPreflightPolicy.rangeSelectionMaximumDuration`).
    static let maximumDuration = try! MediaTime(value: 26, timescale: 5)

    static func validateEffectiveDuration(_ duration: MediaTime) throws {
        guard duration > .zero else {
            throw DomainValidationError.invalidClipDuration
        }

        guard duration <= maximumDuration else {
            throw DomainValidationError.clipDurationExceedsMaximum
        }
    }
}
