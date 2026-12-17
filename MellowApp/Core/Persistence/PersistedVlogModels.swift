import Foundation
import SwiftData

@Model
final class PersistedVlogProject {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var orientationRawValue: String
    // ADR-057 background music, additive optional attributes so stores written before it open unchanged: both nil =
    // no music. Written as a pair by `apply`; a half-written pair is invalid metadata. An identifier the catalog does
    // not know is kept as stored (never dropped); playback treats it as unavailable music.
    var musicTrackID: String?
    var musicVolume: Int?

    @Relationship(deleteRule: .cascade, inverse: \PersistedVlogClip.project)
    var clips: [PersistedVlogClip] = []

    init(
        id: UUID,
        createdAt: Date,
        updatedAt: Date,
        orientationRawValue: String
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.orientationRawValue = orientationRawValue
    }
}

@Model
final class PersistedVlogClip {
    @Attribute(.unique) var id: UUID
    var sourceKindRawValue: String
    var mediaRelativePath: String
    var createdAt: Date
    var sourceDurationValue: Int64
    var sourceDurationTimescale: Int32
    var trimStartValue: Int64
    var trimStartTimescale: Int32
    var trimDurationValue: Int64
    var trimDurationTimescale: Int32
    var framingCenterX: Double?
    var framingCenterY: Double?
    var framingScale: Double?
    var sortOrder: Int
    // Logical deletion (ADR-021), additive optional attributes so stores written before Phase 5
    // STEP 10 open unchanged: nil = active Clip. All four are set together by `apply`.
    var deletedAt: Date?
    var deletionOriginalIndex: Int?
    var deletionPreviousClipID: UUID?
    var deletionNextClipID: UUID?
    // Original accepted editable end (Phase 7 Trim, owner decision 2026-12-15), additive optional attributes so
    // stores written before Phase 7 open unchanged: nil = never trimmed. Both are set together by `apply`.
    var editableEndValue: Int64?
    var editableEndTimescale: Int32?
    // Phase 7 Simple Clip Text (ADR-056): the Clip's ordered captions as one versioned JSON envelope
    // (`ClipCaptionsEnvelope`), an additive optional attribute so stores written before it open unchanged: nil = no
    // captions. Unreadable or unknown-version content is invalid metadata, never an empty list.
    var captionsData: Data?
    // ADR-057 original sound volume (0–100), an additive optional attribute so stores written before it open
    // unchanged: nil = 100 % (unchanged). The default is always written as nil, so an untouched Clip stays nil.
    var audioVolume: Int?
    var project: PersistedVlogProject?

    init(
        id: UUID,
        sourceKindRawValue: String,
        mediaRelativePath: String,
        createdAt: Date,
        sourceDurationValue: Int64,
        sourceDurationTimescale: Int32,
        trimStartValue: Int64,
        trimStartTimescale: Int32,
        trimDurationValue: Int64,
        trimDurationTimescale: Int32,
        framingCenterX: Double?,
        framingCenterY: Double?,
        framingScale: Double?,
        sortOrder: Int,
        deletedAt: Date? = nil,
        deletionOriginalIndex: Int? = nil,
        deletionPreviousClipID: UUID? = nil,
        deletionNextClipID: UUID? = nil
    ) {
        self.id = id
        self.sourceKindRawValue = sourceKindRawValue
        self.mediaRelativePath = mediaRelativePath
        self.createdAt = createdAt
        self.sourceDurationValue = sourceDurationValue
        self.sourceDurationTimescale = sourceDurationTimescale
        self.trimStartValue = trimStartValue
        self.trimStartTimescale = trimStartTimescale
        self.trimDurationValue = trimDurationValue
        self.trimDurationTimescale = trimDurationTimescale
        self.framingCenterX = framingCenterX
        self.framingCenterY = framingCenterY
        self.framingScale = framingScale
        self.sortOrder = sortOrder
        self.deletedAt = deletedAt
        self.deletionOriginalIndex = deletionOriginalIndex
        self.deletionPreviousClipID = deletionPreviousClipID
        self.deletionNextClipID = deletionNextClipID
    }
}

extension PersistedVlogProject {
    convenience init(project: VlogProject) {
        self.init(
            id: project.id,
            createdAt: project.createdAt,
            updatedAt: project.updatedAt,
            orientationRawValue: project.orientation.rawValue
        )

        musicTrackID = project.music?.trackID
        musicVolume = project.music?.volume
        clips = project.durableClips.map(PersistedVlogClip.init(clip:))
        clips.forEach { $0.project = self }
    }

    func apply(_ project: VlogProject) {
        createdAt = project.createdAt
        updatedAt = project.updatedAt
        // Assigned only on a change, so an edit that does not touch the music never dirties these attributes.
        if musicTrackID != project.music?.trackID { musicTrackID = project.music?.trackID }
        if musicVolume != project.music?.volume { musicVolume = project.music?.volume }
    }

    func domainValue() throws -> VlogProject {
        guard let orientation = ProjectOrientation(rawValue: orientationRawValue) else {
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        let music: ProjectMusic?
        switch (musicTrackID, musicVolume) {
        case (nil, nil):
            music = nil
        case let (trackID?, volume?):
            do { music = try ProjectMusic(trackID: trackID, volume: volume) } catch { throw ProjectRepositoryError.invalidPersistedMetadata }
        default:
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        let domainClips = try clips.map { try $0.domainValue(projectID: id) }
        return try VlogProject(
            id: id,
            createdAt: createdAt,
            updatedAt: updatedAt,
            orientation: orientation,
            clips: domainClips.filter { !$0.isPendingDeletion },
            deletedClips: domainClips.filter(\.isPendingDeletion),
            music: music
        )
    }
}

extension PersistedVlogClip {
    convenience init(clip: VlogClip) {
        self.init(
            id: clip.id,
            sourceKindRawValue: clip.sourceKind.rawValue,
            mediaRelativePath: clip.mediaRelativePath.value,
            createdAt: clip.createdAt,
            sourceDurationValue: clip.sourceDuration.value,
            sourceDurationTimescale: clip.sourceDuration.timescale,
            trimStartValue: clip.trimStart.value,
            trimStartTimescale: clip.trimStart.timescale,
            trimDurationValue: clip.trimDuration.value,
            trimDurationTimescale: clip.trimDuration.timescale,
            framingCenterX: clip.framing?.normalizedCenterX,
            framingCenterY: clip.framing?.normalizedCenterY,
            framingScale: clip.framing?.scale,
            sortOrder: clip.sortOrder,
            deletedAt: clip.deletion?.deletedAt,
            deletionOriginalIndex: clip.deletion?.originalIndex,
            deletionPreviousClipID: clip.deletion?.previousClipID,
            deletionNextClipID: clip.deletion?.nextClipID
        )
        editableEndValue = clip.editableEnd?.value
        editableEndTimescale = clip.editableEnd?.timescale
        captionsData = try? ClipCaptionsEnvelope.encode(clip.captions)
        audioVolume = Self.storedAudioVolume(clip.audioVolume)
    }

    /// The default (100 %) is stored as nil.
    static func storedAudioVolume(_ volume: Int) -> Int? { volume == AudioVolume.originalDefault ? nil : volume }

    func apply(_ clip: VlogClip) {
        sourceKindRawValue = clip.sourceKind.rawValue
        mediaRelativePath = clip.mediaRelativePath.value
        createdAt = clip.createdAt
        sourceDurationValue = clip.sourceDuration.value
        sourceDurationTimescale = clip.sourceDuration.timescale
        trimStartValue = clip.trimStart.value
        trimStartTimescale = clip.trimStart.timescale
        trimDurationValue = clip.trimDuration.value
        trimDurationTimescale = clip.trimDuration.timescale
        framingCenterX = clip.framing?.normalizedCenterX
        framingCenterY = clip.framing?.normalizedCenterY
        framingScale = clip.framing?.scale
        sortOrder = clip.sortOrder
        deletedAt = clip.deletion?.deletedAt
        deletionOriginalIndex = clip.deletion?.originalIndex
        deletionPreviousClipID = clip.deletion?.previousClipID
        deletionNextClipID = clip.deletion?.nextClipID
        editableEndValue = clip.editableEnd?.value
        editableEndTimescale = clip.editableEnd?.timescale
        captionsData = try? ClipCaptionsEnvelope.encode(clip.captions)
        let storedVolume = Self.storedAudioVolume(clip.audioVolume)
        if audioVolume != storedVolume { audioVolume = storedVolume }
    }

    func domainValue(projectID: UUID) throws -> VlogClip {
        guard let sourceKind = ClipSourceKind(rawValue: sourceKindRawValue) else {
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        let framing: ClipFraming?
        switch (framingCenterX, framingCenterY, framingScale) {
        case (nil, nil, nil):
            framing = nil
        case let (centerX?, centerY?, scale?):
            framing = ClipFraming(
                normalizedCenterX: centerX,
                normalizedCenterY: centerY,
                scale: scale
            )
        default:
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        // A deletion record needs its timestamp and original index; a half-written record is
        // treated as invalid metadata rather than silently resurrecting or dropping the Clip.
        let deletion: ClipDeletionRecord?
        switch (deletedAt, deletionOriginalIndex) {
        case (nil, nil):
            deletion = nil
        case let (deletedAt?, originalIndex?):
            deletion = try ClipDeletionRecord(
                deletedAt: deletedAt,
                originalIndex: originalIndex,
                previousClipID: deletionPreviousClipID,
                nextClipID: deletionNextClipID
            )
        default:
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        // The editable end is written as a pair; a half-written one is invalid metadata, never guessed.
        let editableEnd: MediaTime?
        switch (editableEndValue, editableEndTimescale) {
        case (nil, nil):
            editableEnd = nil
        case let (value?, timescale?):
            editableEnd = try MediaTime(value: value, timescale: timescale)
        default:
            throw ProjectRepositoryError.invalidPersistedMetadata
        }

        let captions: [ClipCaption]
        do { captions = try ClipCaptionsEnvelope.decode(captionsData) } catch { throw ProjectRepositoryError.invalidPersistedMetadata }

        // nil = 100 %; a stored value outside 0–100 is invalid metadata, never clamped.
        let volume = audioVolume ?? AudioVolume.originalDefault
        guard AudioVolume.isValid(volume) else { throw ProjectRepositoryError.invalidPersistedMetadata }

        return try VlogClip(
            id: id,
            projectID: projectID,
            sourceKind: sourceKind,
            mediaRelativePath: try RelativeMediaPath(mediaRelativePath),
            createdAt: createdAt,
            sourceDuration: try MediaTime(value: sourceDurationValue, timescale: sourceDurationTimescale),
            trimStart: try MediaTime(value: trimStartValue, timescale: trimStartTimescale),
            trimDuration: try MediaTime(value: trimDurationValue, timescale: trimDurationTimescale),
            framing: framing,
            editableEnd: editableEnd,
            captions: captions,
            audioVolume: volume,
            sortOrder: sortOrder,
            deletion: deletion
        )
    }
}
