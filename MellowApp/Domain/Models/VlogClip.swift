import Foundation

struct VlogClip: Identifiable, Equatable, Sendable {
    let id: UUID
    let projectID: UUID
    let sourceKind: ClipSourceKind
    let mediaRelativePath: RelativeMediaPath
    let createdAt: Date
    let sourceDuration: MediaTime
    let trimStart: MediaTime
    let trimDuration: MediaTime
    let framing: ClipFraming?
    /// The end of the Clip's original accepted editable range, in Clip media time (Phase 7 Trim, owner decision
    /// 2026-12-15). Recorded by the first Trim and never moved by a later one, so normalization padding past the
    /// accepted source duration (`sourceDuration` is the working file's duration, ADR-045 §7) never becomes
    /// editable. Nil only for a Clip that was never trimmed: its untrimmed range is then the accepted range
    /// (`acceptedEditableEnd`). `sourceDuration` keeps its meaning.
    let editableEnd: MediaTime?
    /// Phase 7 Simple Clip Text (B-1): the Clip's ordered, independent captions (empty for every Clip before it).
    let captions: [ClipCaption]
    /// ADR-057: the Clip's original sound volume, 0–100 % (100 = unchanged, the default for every Clip before it).
    /// Belongs to the Clip, so it moves with it on reorder and returns with it on Undo.
    let audioVolume: Int
    let sortOrder: Int
    /// Non-nil while the Clip is logically deleted (pending deletion). Active Clips carry nil.
    /// Never set by editing; only `VlogProject.deleteClip` / `restoreDeletedClip` move a Clip
    /// between the active timeline and the durable deleted set.
    let deletion: ClipDeletionRecord?

    init(
        id: UUID = UUID(),
        projectID: UUID,
        sourceKind: ClipSourceKind,
        mediaRelativePath: RelativeMediaPath,
        createdAt: Date = .now,
        sourceDuration: MediaTime,
        trimStart: MediaTime = .zero,
        trimDuration: MediaTime,
        framing: ClipFraming? = nil,
        editableEnd: MediaTime? = nil,
        captions: [ClipCaption] = [],
        audioVolume: Int = AudioVolume.originalDefault,
        sortOrder: Int,
        deletion: ClipDeletionRecord? = nil
    ) throws {
        guard sourceDuration > .zero else {
            throw DomainValidationError.invalidClipDuration
        }

        guard trimStart >= .zero else {
            throw DomainValidationError.invalidTrimStart
        }

        try ClipPolicy.validateEffectiveDuration(trimDuration)

        guard trimStart + trimDuration <= sourceDuration else {
            throw DomainValidationError.trimRangeExceedsSourceDuration
        }

        if let editableEnd {
            guard editableEnd > .zero, editableEnd <= sourceDuration else {
                throw DomainValidationError.invalidEditableEnd
            }
            guard trimStart + trimDuration <= editableEnd else {
                throw DomainValidationError.trimRangeExceedsEditableEnd
            }
        }

        self.id = id
        self.projectID = projectID
        self.sourceKind = sourceKind
        self.mediaRelativePath = mediaRelativePath
        self.createdAt = createdAt
        self.sourceDuration = sourceDuration
        self.trimStart = trimStart
        self.trimDuration = trimDuration
        self.framing = framing
        self.editableEnd = editableEnd
        guard AudioVolume.isValid(audioVolume) else {
            throw DomainValidationError.invalidAudioVolume
        }

        self.captions = captions
        self.audioVolume = audioVolume
        self.sortOrder = sortOrder
        self.deletion = deletion
    }

    var isPendingDeletion: Bool { deletion != nil }

    var effectiveDuration: MediaTime {
        trimDuration
    }

    /// The end of the original accepted editable range: the recorded one, or — for a Clip that was never trimmed —
    /// the end of its untrimmed range. Nil when it cannot be resolved safely: no recorded end and a range that does
    /// not start at zero (never derived from an already shortened range).
    var acceptedEditableEnd: MediaTime? {
        if let editableEnd { return editableEnd }
        return trimStart == .zero ? trimDuration : nil
    }

    /// The same Clip with a new trim range inside its accepted editable range; identity, media, ordering, framing
    /// and every other field unchanged. The resolved editable end is recorded, so a later re-trim (after relaunch
    /// too) keeps the original bound.
    func trimmed(start: MediaTime, duration: MediaTime) throws -> VlogClip {
        guard let end = acceptedEditableEnd else { throw DomainValidationError.editableEndUnresolvable }
        guard start + duration <= end else { throw DomainValidationError.trimRangeExceedsEditableEnd }
        return try VlogClip(
            id: id, projectID: projectID, sourceKind: sourceKind, mediaRelativePath: mediaRelativePath, createdAt: createdAt,
            sourceDuration: sourceDuration, trimStart: start, trimDuration: duration, framing: framing, editableEnd: end,
            captions: captions, audioVolume: audioVolume, sortOrder: sortOrder, deletion: deletion
        )
    }

    /// The same Clip with a new framing (nil = the default centred Fill + Crop); identity, media, ordering, the trim
    /// range and `editableEnd` unchanged — a framing-only edit never changes the Clip's duration (Phase 7 Framing).
    func reframed(_ framing: ClipFraming?) throws -> VlogClip {
        try VlogClip(
            id: id, projectID: projectID, sourceKind: sourceKind, mediaRelativePath: mediaRelativePath, createdAt: createdAt,
            sourceDuration: sourceDuration, trimStart: trimStart, trimDuration: trimDuration, framing: framing,
            editableEnd: editableEnd, captions: captions, audioVolume: audioVolume, sortOrder: sortOrder, deletion: deletion
        )
    }

    /// The same Clip with a new caption list; identity, media, ordering, trim range, `editableEnd` and framing unchanged —
    /// a caption-only edit never changes the Clip's duration or crop (Phase 7 Simple Clip Text).
    func recaptioned(_ captions: [ClipCaption]) throws -> VlogClip {
        guard ClipCaptionPolicy.isValid(captions) else { throw DomainValidationError.invalidCaptions }
        return try VlogClip(
            id: id, projectID: projectID, sourceKind: sourceKind, mediaRelativePath: mediaRelativePath, createdAt: createdAt,
            sourceDuration: sourceDuration, trimStart: trimStart, trimDuration: trimDuration, framing: framing,
            editableEnd: editableEnd, captions: captions, audioVolume: audioVolume, sortOrder: sortOrder, deletion: deletion
        )
    }

    /// The same Clip with a new original sound volume (ADR-057); everything else unchanged.
    func withAudioVolume(_ volume: Int) throws -> VlogClip {
        try VlogClip(
            id: id, projectID: projectID, sourceKind: sourceKind, mediaRelativePath: mediaRelativePath, createdAt: createdAt,
            sourceDuration: sourceDuration, trimStart: trimStart, trimDuration: trimDuration, framing: framing,
            editableEnd: editableEnd, captions: captions, audioVolume: volume, sortOrder: sortOrder, deletion: deletion
        )
    }

    func assigningSortOrder(_ sortOrder: Int) throws -> VlogClip {
        try assigning(sortOrder: sortOrder, deletion: deletion)
    }

    /// Same identity, media and edit metadata; only the ordering / deletion state changes.
    func assigning(sortOrder: Int, deletion: ClipDeletionRecord?) throws -> VlogClip {
        try VlogClip(
            id: id,
            projectID: projectID,
            sourceKind: sourceKind,
            mediaRelativePath: mediaRelativePath,
            createdAt: createdAt,
            sourceDuration: sourceDuration,
            trimStart: trimStart,
            trimDuration: trimDuration,
            framing: framing,
            editableEnd: editableEnd,
            captions: captions,
            audioVolume: audioVolume,
            sortOrder: sortOrder,
            deletion: deletion
        )
    }
}
