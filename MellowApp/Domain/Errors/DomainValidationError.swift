enum DomainValidationError: Error, Equatable {
    case invalidTimeScale
    case invalidClipDuration
    case clipDurationExceedsMaximum
    case invalidTrimStart
    case trimRangeExceedsSourceDuration
    /// The trim range would reach past the Clip's original accepted editable end (normalization padding).
    case trimRangeExceedsEditableEnd
    /// A stored editable end that is not within `0 < end <= sourceDuration`.
    case invalidEditableEnd
    /// The original editable end of a legacy Clip cannot be resolved safely (it was never recorded and the
    /// stored range is not the untrimmed one), so the Clip is not trimmed.
    case editableEndUnresolvable
    /// A caption list with an empty / whitespace-only text, a duplicate identity or an out-of-range placement.
    case invalidCaptions
    case invalidMediaRelativePath
    case clipProjectMismatch
    case duplicateClipSortOrder
    case clipNotFound
    case invalidReorderIndex
    case invalidDeletionRecord
    case clipDeletionStateMismatch
    case clipNotPendingDeletion
}
