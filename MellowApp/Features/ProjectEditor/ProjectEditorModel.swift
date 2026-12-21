import CoreGraphics
import CoreMedia
import Foundation
import Observation

/// Per-clip thumbnail presentation state. Presentation only — never persisted. Derived-data failure
/// (`.unavailable`) and structural media unavailability (`.mediaUnavailable`, ADR-040) are distinct
/// states: the first is "the file is there but no frame could be made", the second is "there is no
/// file to read" and it is never requested again while it holds.
enum ClipThumbnailPresentation: Equatable {
    case loading
    case ready(CGImage)
    /// Generation failed (unreadable / no frame / generation error) for media that structurally
    /// exists. The Clip keeps its slot; the view shows a calm neutral placeholder.
    case unavailable
    /// The Clip's Project-owned media is missing (`ClipAvailability.unavailable`). Derived from the
    /// availability state, not from a thumbnail result; no thumbnail is requested for it.
    case mediaUnavailable

    static func == (lhs: ClipThumbnailPresentation, rhs: ClipThumbnailPresentation) -> Bool {
        switch (lhs, rhs) {
        case (.loading, .loading), (.unavailable, .unavailable), (.mediaUnavailable, .mediaUnavailable): return true
        case (.ready(let a), .ready(let b)): return a === b
        default: return false
        }
    }
}

/// Recoverable, dismissible outcome of an Editor mutation (ARCHITECTURE §57). The Editor still shows
/// the last confirmed state; nothing was published for the failed edit.
enum ProjectEditorMessage: Equatable {
    /// Undo / Redo could not even build the target state (before any save attempt).
    case undoFailed
    case redoFailed
    /// `priorConfirmed` after a thrown save of Reorder / Delete / Undo / Redo (owner decision 2026-10-05):
    /// acknowledgement only, never used for a successful save or an uncertain outcome.
    case changesNotSaved
    /// `priorConfirmed` after a thrown save of Add / Replace (ADR-050 050-D D8.5a P6): acknowledgement only.
    case addNotSaved
    case replaceNotSaved
    /// Clip acquisition (Add, ADR-037 — and Replace, ADR-040, which reuses the SAME preparation
    /// outcomes and copy): the typed outcomes of Select Clips, one message per operation.
    case addRequiresImportPreparation(Phase5ReadyVerdict.PreparationReason)
    case addInvalidMedia
    /// The Phase 5 final guard in the appender's validation (unchanged copy).
    case addInsufficientStorage
    /// Copy admission (ADR-050 050-C C0 / C0a) refused an incoming file for Add or Replace, or its transfer copy ran out
    /// of space after C0 (OC-6 option 2): ADR-042 R4 §4.
    case addImportStorageInsufficient
    case addFailed
    /// Replace (ADR-040) generic failure: the original unavailable Clip is exactly as it was.
    case replaceFailed
    /// Phase 6 Add / Replace: the consolidated exclusion notice (after a confirmed Add) or the single-candidate
    /// rejection (ADR-042 R2–R4, ADR-043 R1, ADR-044 R1) — shared accepted copy.
    case selectionNotice(ImportSelectionNotice)
    /// D7b §1: a retained source became invalid for a Retry.
    case sourceUnavailableForRetry
    /// D7a §5 U3: restoration / cleanup could not be verified (not committed); no Retry.
    case cleanupUnresolved

    var title: String {
        switch self {
        case .undoFailed: return L("실행 취소하지 못했어요.")
        case .redoFailed: return L("다시 실행하지 못했어요.")
        case .changesNotSaved: return L("변경사항을 저장하지 못했어요")
        case .addNotSaved: return L("영상을 추가하지 못했어요")
        case .replaceNotSaved: return L("클립을 교체하지 못했어요")
        case .addRequiresImportPreparation(let reason): return ProjectMediaValidationCopy.preparationTitle(reason)
        case .addInvalidMedia: return ProjectMediaValidationCopy.invalidMediaTitle
        case .addInsufficientStorage, .addImportStorageInsufficient: return ProjectMediaValidationCopy.insufficientStorageTitle
        case .addFailed: return L("클립을 추가하지 못했어요.")
        case .replaceFailed: return L("클립을 교체하지 못했어요")
        case .selectionNotice(let notice): return notice.title
        case .sourceUnavailableForRetry: return ProjectsEntryModel.CompositionMessage.sourceUnavailableForRetry.title
        case .cleanupUnresolved: return ProjectsEntryModel.CompositionMessage.cleanupUnresolved.title
        }
    }
    var message: String {
        switch self {
        case .addRequiresImportPreparation(let reason): return ProjectMediaValidationCopy.preparationMessage(reason)
        case .addInvalidMedia: return ProjectMediaValidationCopy.invalidMediaMessage
        case .addInsufficientStorage: return ProjectMediaValidationCopy.insufficientStorageMessage
        case .addImportStorageInsufficient: return ProjectMediaValidationCopy.importStorageInsufficientMessage
        case .addFailed, .replaceFailed: return L("다시 시도해주세요. 프로젝트는 그대로 있어요.")
        case .changesNotSaved, .addNotSaved, .replaceNotSaved: return L("프로젝트에 변경사항이 저장되지 않았어요.")
        case .undoFailed, .redoFailed: return L("다시 시도해주세요.")
        case .selectionNotice(let notice): return notice.message
        case .sourceUnavailableForRetry: return ProjectsEntryModel.CompositionMessage.sourceUnavailableForRetry.message
        case .cleanupUnresolved: return ProjectsEntryModel.CompositionMessage.cleanupUnresolved.message
        }
    }
}

/// Why the Editor is locked and must be left for the Projects screen (ADR-050 050-D D8.5a P2 / P3 and the
/// owner's Editor decisions of 2026-10-05). While set, every mutation entry point is refused; there is no
/// automatic reload — the user returns to Projects and reopens through the gated load (empty history).
enum EditorReconciliation: Equatable {
    /// U1: the save returned but its result could not be confirmed (`committedUnverified`).
    case saveUnverified
    /// U2: the save threw and nothing could be confirmed (`indeterminate`).
    case saveIndeterminate
    /// Before any save: the stored Project differs from this Editor's state, or could not be read.
    case recheckRequired
    /// Before any save: the Project row is gone.
    case projectMissing

    static let returnAction = L("프로젝트 화면으로")

    var title: String {
        switch self {
        case .saveUnverified: return L("저장 확인이 필요해요")
        case .saveIndeterminate: return L("저장 결과를 확인하지 못했어요")
        case .recheckRequired: return L("프로젝트를 다시 확인해주세요")
        case .projectMissing: return L("프로젝트를 찾을 수 없어요")
        }
    }

    var message: String {
        switch self {
        case .saveUnverified: return L("변경사항은 저장되었지만 지금은 확인하지 못했어요. 프로젝트 화면에서 다시 열어 확인해주세요.")
        case .saveIndeterminate: return L("변경사항이 저장되었는지 지금은 알 수 없어요. 프로젝트 화면에서 다시 열어 확인해주세요.")
        case .recheckRequired: return L("프로젝트 화면에서 다시 열어 확인해주세요.")
        case .projectMissing: return L("프로젝트 화면에서 다시 확인해주세요.")
        }
    }
}

/// The acquisition boundary the Editor's Add Clips (ADR-037) and Replace (ADR-040) use: the same
/// selector / store / gate / validator chain as Select Clips, scoped to the loaded Project. Absent
/// (nil) only in unit tests that never acquire.
@MainActor
struct EditorClipAcquisition {
    let mediaStore: any ProjectMediaStoring
    let mediaSelector: any ProjectMediaSelecting
    let storageGate: any ProjectStorageGating
    let appender: ProjectClipAppendCoordinator
    /// The shared Project lifecycle gate (ADR-039): target revalidation, materialisation and the commit
    /// run inside it. Must be the app's single instance, the same one cleanup / composition use.
    let lifecycle: ProjectLifecycleOperationGate
    /// Phase 6 Add / Replace (2026-10-06): preflight + `ImportAttemptCoordinator` + `ImportRetryController`. With these
    /// set, the Phase 5 validator / materialization path and its commit-time final guard are not used (D7b §3).
    var importServices: ImportFlowServices? = nil
    /// Lets an Editor-route removal wait for this Project's import before the Editor-exit cleanup (decision 3).
    var importActivity: ImportOperationActivity? = nil
    /// Route identity of `.projectEditor(projectID)` at operation start (D7b §4).
    var makeRouteProbe: ((UUID) -> () -> Bool)? = nil
    #if DEBUG
    /// UI-test seam (`-uiTestCrashAfterAddMaterialize`): runs right after the batch is materialised
    /// and before it is committed — the STEP 12B crash window. Nil in every production path.
    var debugAfterMaterialize: (@MainActor () -> Void)? = nil
    #endif
}

/// The persistent, editor-relevant state one edit changes (ADR-038): the durable clip sets and the
/// selection. Deliberately excludes transient state (thumbnails, drag preview, messages, commit
/// flags, the history itself) and the Project's identity / timestamps — a restore re-applies these
/// sets to the *current* Project with a fresh `updatedAt`, never an old one.
struct EditorEditState: Equatable, Sendable {
    let clips: [VlogClip]
    let deletedClips: [VlogClip]
    /// ADR-057: the Project's background music (Clip volumes travel with the Clips).
    let music: ProjectMusic?
    let selectedClipID: UUID?

    init(project: VlogProject, selectedClipID: UUID?) {
        clips = project.clips
        deletedClips = project.deletedClips
        music = project.music
        self.selectedClipID = selectedClipID
    }
}

/// A Phase 6 Add / Replace that completed through `다시 시도` (accessibility announcement only).
struct EditorImportCompletion: Equatable {
    let id = UUID()
    let replaced: Bool
    let count: Int
}

/// One successful, persisted Editor edit in the session history (ADR-038): the state before and
/// after, plus what kind of edit it was (for the Undo / Redo hints). Value-only, metadata-only —
/// no media bytes, no images, no closures — so an unbounded session history is cheap.
struct EditorHistoryEntry: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case reorder
        case delete
        case add
        /// ADR-040: one unavailable Clip replaced by one NEW Clip in the same logical slot.
        case replace
        /// Phase 7: one confirmed Trim (`완료`) of one Clip.
        case trim
        /// Phase 7 Framing: one confirmed framing change (`완료`) of one Clip.
        case framing
        /// Phase 7 Simple Clip Text (ADR-056): one confirmed caption change (`완료`) of one Clip.
        case captions
        /// Phase 7: one `완료` that changed more than one of Trim, framing and captions of one Clip (still one entry).
        case clipEdit
        /// ADR-057: one `적용` of the Sound screen (any number of Clip volumes and the music, together).
        case sound

        /// Short Korean description used in accessibility hints ("클립 삭제 실행 취소").
        var description: String {
            switch self {
            case .reorder: return L("클립 순서 변경")
            case .delete: return L("클립 삭제")
            case .add: return L("클립 추가")
            case .replace: return L("클립 교체")
            case .trim: return L("클립 길이 조절")
            case .framing: return L("클립 구도 조절")
            case .captions: return L("클립 자막")
            case .clipEdit: return L("클립 편집")
            case .sound: return L("소리")
            }
        }
    }

    let kind: Kind
    let before: EditorEditState
    let after: EditorEditState
}

/// The tool shown in the edit mode's tool row (Phase 7): `길이 조절`, `구도 조절` (Option C-1) or `자막` (B-1, ADR-056).
enum ClipEditTool: Equatable, Sendable { case trim, framing, captions }

/// The open Sound Editing stage (ADR-057, ADR-059): ONE draft over every active Clip's original sound and the Project
/// music. Nothing is written until the stage is left through `이전` or `다음`, which save a changed draft once (one
/// history entry) and an unchanged one not at all. `repeatsCurrentClip` is a temporary playback preference, never
/// saved; it starts off (whole-project playback is the default, ADR-059).
struct SoundEditSession: Equatable {
    let id = UUID()
    let originalClipVolumes: [UUID: Int]
    let originalMusic: ProjectMusic?
    var clipVolumes: [UUID: Int]
    var musicTrackID: String?
    /// The draft music volume (meaningful while a track is chosen).
    var musicVolume: Int
    /// The volume a speaker button restores (the last non-zero one).
    var restoreClipVolumes: [UUID: Int]
    var restoreMusicVolume: Int
    var repeatsCurrentClip = false

    init(clips: [VlogClip], music: ProjectMusic?) {
        let volumes = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, $0.audioVolume) })
        originalClipVolumes = volumes
        originalMusic = music
        clipVolumes = volumes
        musicTrackID = music?.trackID
        musicVolume = music?.volume ?? AudioVolume.musicInitial
        restoreClipVolumes = volumes.mapValues { $0 > 0 ? $0 : AudioVolume.originalDefault }
        restoreMusicVolume = (music?.volume).flatMap { $0 > 0 ? $0 : nil } ?? AudioVolume.musicInitial
    }

    var music: ProjectMusic? { musicTrackID.flatMap { try? ProjectMusic(trackID: $0, volume: musicVolume) } }
    var hasChanges: Bool { clipVolumes != originalClipVolumes || music != originalMusic }
    /// The levels the preview plays while the screen is open.
    var levels: PreviewAudioLevels { PreviewAudioLevels(clipVolumes: clipVolumes, musicVolume: musicVolume) }
    func volume(of clipID: UUID) -> Int { clipVolumes[clipID] ?? AudioVolume.originalDefault }
}

/// ADR-059 three-stage workflow: `영상 편집` → `소리 편집` → `최종 확인`.
enum EditorStage: Equatable, Sendable { case video, sound, review }

/// ADR-059 `순서` tool: the selected Clip and the position it would move to. Nothing is written until `완료`, which
/// commits ONE reorder through the existing reorder path; `취소` drops it.
struct ClipOrderDraft: Equatable {
    let clipID: UUID
    let originalIndex: Int
    var destination: Int
    var hasChanges: Bool { destination != originalIndex }
}

/// The style groups of the nested caption editor (`글꼴 / 글자색 / 윤곽선 / 크기 / 위치`), one shown at a time.
enum CaptionStyleCategory: CaseIterable, Equatable, Sendable { case font, color, stroke, size, position }

/// The nested caption editor (`자막 추가` / `자막 편집`) of one caption, inside the Clip Edit draft. Its text is kept
/// raw while typing (marked text, line breaks) and validated only by `적용`; `취소` drops only this caption's change.
struct CaptionEditorDraft: Equatable {
    let captionID: UUID
    /// The caption before this nested edit; nil for `자막 추가`.
    let original: ClipCaption?
    var text: String
    var style: ClipCaptionStyle
    var placement: ClipCaptionPlacement
    var category: CaptionStyleCategory = .font
    /// `적용` found no text: the inline notice is shown until the text changes.
    var showsEmptyNotice = false
    /// The `불투명도` slider is being dragged: the selection box is hidden so the faded caption is seen on its own.
    var isAdjustingOpacity = false
    /// The `글자 크기` slider is being dragged: likewise, so the caption's real extent is seen.
    var isAdjustingSize = false

    /// A style slider is being dragged: the preview hides this caption's selection box until it is released.
    var hidesSelection: Bool { isAdjustingOpacity || isAdjustingSize }

    var isNew: Bool { original == nil }

    /// The caption as it is drawn while editing (nil while the text is still empty).
    var previewCaption: ClipCaption? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return ClipCaption(id: captionID, text: text, style: style, placement: placement)
    }
}

/// The B-layout edit mode of one selected Clip (Phase 7, owner decisions 2026-12-15 / 2026-12-16): opened by `편집`,
/// holding ONE draft of the Clip's Trim and framing until `완료` (one commit, one history entry) or `취소` (the whole
/// draft discarded). Switching tools keeps both parts of the draft. Presentation and draft state only — nothing here
/// is persisted until `완료` commits through the gated edit path.
struct ClipEditSession: Equatable {
    /// Identity of this session: asynchronous results (grid, filmstrip) of an earlier session are stale.
    let id = UUID()
    let clipID: UUID
    /// The Clip's media is structurally unavailable: only `삭제` is offered.
    let isClipUnavailable: Bool
    /// The committed range when the session opened; nil when the Clip cannot be trimmed (unavailable, or its
    /// original editable end cannot be resolved).
    let original: ClipTrimSelection?
    /// The draft range (frame-snapped).
    var selection: ClipTrimSelection?
    /// The Clip's Trim grid, once its frame duration is known.
    var grid: ClipTrimGrid?
    /// The frame duration could not be read: the handles stay disabled (Cancel / Delete still work).
    var gridFailed = false
    /// The active tool.
    var tool: ClipEditTool = .trim
    /// The committed framing when the session opened (nil = default centred Fill + Crop).
    var originalFraming: ClipFraming?
    /// The framing draft (nil = default centred Fill + Crop).
    var framing: ClipFraming?
    /// The Clip's oriented presentation geometry, once its size is known (Framing needs it).
    var framingGeometry: ClipFramingGeometry?
    /// The presentation size could not be read: the crop cannot be adjusted (Cancel / Delete still work).
    var framingFailed = false
    /// The committed captions when the session opened (ADR-056).
    var originalCaptions: [ClipCaption] = []
    /// The caption list draft (ordered).
    var captions: [ClipCaption] = []
    /// The open nested caption editor, if any.
    var captionEditor: CaptionEditorDraft?

    var hasTrimChanges: Bool {
        guard let original, let selection else { return false }
        return !selection.isSameRange(as: original)
    }

    /// True when the framing draft describes a different crop than the committed one.
    var hasFramingChanges: Bool {
        if let framingGeometry { return !framingGeometry.isSame(framing, originalFraming) }
        return framing != originalFraming
    }

    var hasCaptionChanges: Bool { captions != originalCaptions }

    var hasChanges: Bool { hasTrimChanges || hasFramingChanges || hasCaptionChanges }

    /// How many kinds of change the draft holds (one `완료` is still one history entry).
    var changedKinds: [EditorHistoryEntry.Kind] {
        [hasTrimChanges ? .trim : nil, hasFramingChanges ? .framing : nil, hasCaptionChanges ? .captions : nil].compactMap { $0 }
    }

    /// The captions drawn on the preview: the draft list with the nested edit applied (a new caption appears once it
    /// has text).
    var displayedCaptions: [ClipCaption] {
        guard let editor = captionEditor else { return captions }
        guard let edited = editor.previewCaption else { return captions.filter { $0.id != editor.captionID } }
        if let index = captions.firstIndex(where: { $0.id == editor.captionID }) {
            var list = captions
            list[index] = edited
            return list
        }
        return captions + [edited]
    }

    /// `자막` can be used: not for an unavailable Clip.
    var canEditCaptions: Bool { !isClipUnavailable }

    /// True when the handles and the filmstrip can be used.
    var canAdjust: Bool { !isClipUnavailable && selection != nil && grid?.canTrim == true }

    /// True when the crop can be moved, resized and reset.
    var canAdjustFraming: Bool { !isClipUnavailable && framingGeometry != nil }

    /// The draft crop, in presentation pixels.
    var cropRect: CGRect? { framingGeometry?.rect(for: framing) }

    /// `초기화` applies: the draft is not the default centred Fill + Crop.
    var canResetFraming: Bool {
        guard let framingGeometry, let cropRect else { return false }
        return canAdjustFraming && !framingGeometry.isDefault(cropRect)
    }
}

/// What one Clip thumbnail depends on: the Clip, its media reference, its effective trim range and its framing.
struct ClipThumbnailSource: Hashable, Sendable {
    let clipID: UUID
    let mediaRelativePath: RelativeMediaPath
    let trimStart: MediaTime
    let trimDuration: MediaTime
    let framing: ClipFraming?

    init(_ clip: VlogClip) {
        (clipID, mediaRelativePath, trimStart, trimDuration, framing) = (clip.id, clip.mediaRelativePath, clip.trimStart, clip.trimDuration, clip.framing)
    }

    init(_ request: ClipThumbnailRequest) {
        (clipID, mediaRelativePath, trimStart, trimDuration, framing) = (request.clipID, request.mediaRelativePath, request.trimStart, request.trimDuration, request.framing)
    }
}

/// Which acquisition transaction owns the picker right now (ADR-037 Add / ADR-040 Replace). One at a
/// time: the two flows share one selector session and one commit path, never two picker presentations.
enum EditorClipAcquisitionMode: Equatable, Sendable {
    case add
    case replace(UUID)
}

/// Presentation state for the Phase 5 Project Editor (ADR-034).
///
/// Holds one loaded Project, its ordered clips, total duration, the selected clip, the per-clip
/// thumbnail presentation and the per-clip derived media availability. STEP 8 added asynchronous
/// thumbnail loading with identity-based stale-result protection; STEP 9 added clip reorder (long
/// press + drag and the non-drag Move Earlier / Move Later actions) with autosave; STEP 10 adds
/// logical Clip delete (ADR-021, durable pending deletion) and the session-local Undo / Redo history
/// (ADR-038); STEP 11 Add Clips (ADR-037); STEP 13 derived unavailability + user-driven Replace
/// (ADR-040). There is still no playback.
///
/// Reorder state is deliberately small and explicit: `project` is the committed state, `previewOrder`
/// the temporary order shown while a drag is in flight, `draggingClipID` the lifted Clip. Nothing is
/// written until the drop; cancel simply drops the preview. Every mutation (reorder, delete, undo,
/// redo, add, replace) commits through the shared lifecycle gate and ONE inner commit path (ADR-050
/// 050-D D8.5a P1 / P7, accepted 2026-10-05): fresh prior read compared with this Editor's state →
/// update expectation → save → fresh observation → classification. Nothing is published before the
/// outcome is `completed`; only then do the state and its single history transition change together.
@Observable
@MainActor
final class ProjectEditorModel {
    /// Point size of one timeline cell (compact 9:16); the pixel budget is derived from it and the
    /// display scale. Presentation constant only — it takes part in the request identity, nothing else.
    static let thumbnailPointSize = CGSize(width: 44, height: 78)

    /// The committed Project: always equal to what the repository last confirmed (or the loaded value).
    private(set) var project: VlogProject
    /// Registered by the timeline strip: centres the selected Clip now, inside the caller's UI update (playback
    /// selection changes, so the follow scroll starts with the highlight; `PreviewSyncMode.presentation`).
    /// `immediate` is true during a live scrubber drag: the strip then jumps without animation.
    @ObservationIgnored var followSelectionNow: ((_ immediate: Bool) -> Void)?
    @ObservationIgnored private let repository: any ProjectRepository
    @ObservationIgnored private let thumbnails: any ClipThumbnailProviding
    @ObservationIgnored private let acquisition: EditorClipAcquisition?
    /// The app's single shared lifecycle gate (ADR-039); every Editor commit runs inside it.
    @ObservationIgnored private let lifecycle: ProjectLifecycleOperationGate
    /// Derived media availability (ADR-040). Nil (unit tests that never load) = every Clip available.
    @ObservationIgnored private let availabilityChecker: (any ClipAvailabilityChecking)?
    private(set) var selectedClipID: UUID?
    private(set) var thumbnailStates: [UUID: ClipThumbnailPresentation] = [:]
    /// Availability by Clip identity, evaluated on load and whenever the active set changes; never
    /// persisted. Entries are kept for Clips that left the active set (a pending Clip that Undo brings
    /// back is re-evaluated by the next load anyway). Absent = not yet evaluated = treated as available.
    private(set) var availabilityByClipID: [UUID: ClipAvailability] = [:]
    /// Identity of the availability evaluation in flight; a result from an older evaluation is stale.
    private var availabilityGeneration = 0
    /// Display scale of the active load; part of every current request identity. Nil while no load
    /// is active, which makes every late result stale.
    private var activeThumbnailScale: CGFloat?

    // MARK: Reorder state

    /// The Clip currently lifted by a long press, or nil when no reorder is in progress.
    private(set) var draggingClipID: UUID?
    /// Temporary logical order shown during the drag (Clip ids). Nil outside a drag. Never persisted
    /// as such — only the drop turns it into a committed order.
    private(set) var previewOrder: [UUID]?
    /// Presentation-only hold of a dropped order while its save is pending (owner decision 2026-10-07, D8.5c
    /// amendment): the timeline keeps the dropped Clip where it was released instead of snapping back to the
    /// last confirmed order. It is never the committed state — `project`, selection and history change only on
    /// `completed` — and it is cleared in the same synchronous step that applies ANY outcome, so a known failure
    /// or a reconciliation lock shows the last confirmed order again.
    private(set) var pendingDropOrder: [UUID]?
    /// True from the moment an edit is requested until its outcome is applied — including the wait for
    /// the lifecycle gate, which is not guaranteed to be short. Every other mutation and drag is refused
    /// meanwhile, and leaving the Editor is disabled (`isNavigationLocked`).
    private(set) var isCommittingMutation = false
    /// Set when the Editor can no longer present its state as the saved one; never cleared by this model.
    private(set) var reconciliation: EditorReconciliation?
    /// Incremented once per successful reorder-mode activation — the haptic trigger and the only
    /// observable of the activation event.
    private(set) var reorderActivationCount = 0
    /// Recoverable autosave failure to present; the committed state has already been rolled back.
    var editorMessage: ProjectEditorMessage?
    #if DEBUG
    /// UI-test seam (`-uiTestEditorGateHold=<ms>`): awaited after the in-flight flag is set and before the gate
    /// is requested. Nil in every production path; absent from Release.
    @ObservationIgnored var debugBeforeEditGate: (@MainActor () async -> Void)?
    #endif

    // MARK: Session history (ADR-038)

    /// Chronological edit history of THIS Editor session: `undoStack.last` is the most recent
    /// successful edit, `redoStack.last` the most recently undone one. In memory only — a new model
    /// (reopened Editor, relaunch) starts empty while the durable Project stays as last autosaved.
    /// Unbounded for the session: entries hold clip metadata values only (no media, no images).
    private(set) var undoStack: [EditorHistoryEntry] = []
    private(set) var redoStack: [EditorHistoryEntry] = []

    /// Non-nil from the acquisition tap ("+" or `클립 교체`) until that transaction resolves (picker
    /// open, transferring, validating, materialising, committing). Every other mutation — and a
    /// second acquisition of either kind — is refused meanwhile, so two pickers can never be presented.
    private(set) var acquisitionMode: EditorClipAcquisitionMode?

    /// The open Clip edit mode (`편집`), or nil. While set, every other Editor mutation, selection change, drag and
    /// acquisition is refused; only the session's own `완료` / `취소` / `삭제` act.
    private(set) var editSession: ClipEditSession?
    /// The open Sound screen (`소리`, ADR-057), or nil. While set, every other Editor mutation, drag, acquisition and
    /// the edit mode are refused; selection still moves (clip navigation and playback follow).
    private(set) var soundSession: SoundEditSession?
    /// ADR-059: the current workflow stage. Navigation itself never writes; leaving `소리 편집` applies its draft.
    private(set) var stage: EditorStage = .video
    /// ADR-059 `순서` tool draft, or nil.
    private(set) var orderDraft: ClipOrderDraft?
    /// ADR-058: the range step of the running Add / Replace operation (presented full screen while non-nil).
    private(set) var rangeSelection: ImportRangeSelectionSession?

    /// The range step's cover was dismissed by the system (never by its own buttons, which finish the session first).
    func rangeSelectionDismissed() { rangeSelection?.cancel() }
    /// Filmstrip frames of the open session (presentation only), in time order.
    private(set) var trimFilmstrip: [CGImage] = []
    /// The whole oriented frame under the crop while the Framing tool is shown paused (presentation only).
    private(set) var framingFrame: CGImage?
    @ObservationIgnored private var framingFrameTime: CMTime?
    @ObservationIgnored private var framingFrameTask: Task<Void, Never>?
    @ObservationIgnored private let trimMedia: (any ClipTrimMediaProviding)?
    @ObservationIgnored private var trimMediaTask: Task<Void, Never>?
    /// The media reference and trim range each ready thumbnail was generated for (stale-thumbnail invalidation).
    @ObservationIgnored private var thumbnailSources: [UUID: ClipThumbnailSource] = [:]

    /// `lifecycle` must be the app's shared gate (the acquisition boundary carries the same instance). Unit
    /// tests that pass neither get a private gate in DEBUG only; Release requires the shared one.
    /// Set when an Add / Replace completed through a later `다시 시도` (the original call had already returned), so the
    /// view can post the same accessibility announcement as a first-attempt success.
    private(set) var completedRetryImport: EditorImportCompletion?
    /// The shared Phase 6 import operation (sheet, Retry, cancellation, route removal) for Add / Replace.
    @ObservationIgnored let importPresenter = ImportOperationPresenter()
    /// The timeline strip's last horizontal scroll offset in this Editor session (presentation memory only, never
    /// persisted): the strip is rebuilt after a Preparation Sheet (`CoveredByPreparationSheet`) and restores it.
    @ObservationIgnored var timelineScrollOffsetX: CGFloat = 0
    var importPreparation: ImportPreparationProgress? { importPresenter.preparation }
    var isCancellingImport: Bool { importPresenter.isCancellingPreparation }
    var importRetryPrompt: ImportRetryPrompt? {
        get { importPresenter.retryPrompt }
        set { importPresenter.retryPrompt = newValue }
    }
    func retryImport() { importPresenter.retry() }
    func cancelImport() { importPresenter.cancel() }

    init(project: VlogProject, repository: any ProjectRepository, thumbnails: any ClipThumbnailProviding, acquisition: EditorClipAcquisition? = nil, availability: (any ClipAvailabilityChecking)? = nil, lifecycle: ProjectLifecycleOperationGate? = nil, trimMedia: (any ClipTrimMediaProviding)? = nil) {
        self.project = project
        self.trimMedia = trimMedia
        self.repository = repository
        self.thumbnails = thumbnails
        self.acquisition = acquisition
        if let lifecycle, let acquisition {
            precondition(lifecycle === acquisition.lifecycle, "the Editor and its acquisition boundary must share one lifecycle gate")
        }
        #if DEBUG
        self.lifecycle = lifecycle ?? acquisition?.lifecycle ?? ProjectLifecycleOperationGate()
        #else
        guard let gate = lifecycle ?? acquisition?.lifecycle else { preconditionFailure("ProjectEditorModel needs the shared lifecycle gate") }
        self.lifecycle = gate
        #endif
        self.availabilityChecker = availability
        // Default selection: the first clip when the project has clips, otherwise none.
        self.selectedClipID = project.clips.first?.id
    }

    /// Clips in the order the timeline shows: the temporary preview order during a drag, the held dropped
    /// order while that drop's save is pending, otherwise the committed logical order (`VlogProject` keeps
    /// `clips` sorted by `sortOrder`).
    var orderedClips: [VlogClip] {
        guard let order = previewOrder ?? pendingDropOrder else { return project.clips }
        let byID = Dictionary(uniqueKeysWithValues: project.clips.map { ($0.id, $0) })
        return order.compactMap { byID[$0] }
    }

    /// Committed logical order, unaffected by any drag preview.
    var committedClips: [VlogClip] { project.clips }

    /// True while any acquisition (Add or Replace) is in flight.
    var isAcquiringClips: Bool { acquisitionMode != nil }
    var isAddingClips: Bool { acquisitionMode == .add }
    var isReplacingClip: Bool {
        if case .replace = acquisitionMode { return true }
        return false
    }

    /// No mutation may start while another (including an acquisition) is in flight, a clip is lifted, or
    /// the Editor requires reconciliation.
    private var isMutationBlocked: Bool { isCoreMutationBlocked || editSession != nil || soundSession != nil || orderDraft != nil || stage != .video }
    /// The in-flight / lifted / acquiring / locked conditions alone: an open edit session's own commit passes these.
    private var isCoreMutationBlocked: Bool { isCommittingMutation || isAcquiringClips || draggingClipID != nil || reconciliation != nil }
    /// Back / navigation out of the Editor is unavailable only while an edit is being committed.
    var isNavigationLocked: Bool { isCommittingMutation }
    /// Preview playback is held (paused, transport disabled) while any edit is lifted, committed or acquiring,
    /// or the Editor requires reconciliation (ADR-052).
    /// The Sound screen plays the preview itself (ADR-057), so it does not hold it.
    var holdsPreviewPlayback: Bool { isCoreMutationBlocked || editSession != nil || orderDraft != nil }

    var canUndo: Bool { !undoStack.isEmpty && !isMutationBlocked }
    var canRedo: Bool { !redoStack.isEmpty && !isMutationBlocked }
    /// "+" is a production control whenever an acquisition boundary exists (always in the app).
    var supportsAddingClips: Bool { acquisition != nil }
    var canAddClips: Bool { supportsAddingClips && !isMutationBlocked }
    /// Replace (ADR-040) exists ONLY for a selected Clip whose media is structurally unavailable;
    /// healthy Clips never expose it in Phase 5.
    var canReplaceSelectedClip: Bool {
        guard supportsAddingClips, let selectedClipID, availability(for: selectedClipID).isUnavailable else { return false }
        return !isMutationBlocked
    }
    var isSelectedClipUnavailable: Bool {
        guard let selectedClipID else { return false }
        return availability(for: selectedClipID).isUnavailable
    }
    /// The edit Undo would reverse / Redo would reapply (accessibility hints).
    var undoTarget: EditorHistoryEntry.Kind? { undoStack.last?.kind }
    var redoTarget: EditorHistoryEntry.Kind? { redoStack.last?.kind }

    var canDeleteSelectedClip: Bool {
        selectedClip != nil && !isMutationBlocked
    }

    var totalDuration: MediaTime { project.totalDuration }

    /// One-based position of the selected Clip in the current order, and the Clip count (dock indicator,
    /// DESIGN §23). `0 / 0` for an empty project; the index is 0 when nothing is selected.
    var selectedClipPosition: (index: Int, count: Int) {
        let ordered = orderedClips
        let index = selectedClipID.flatMap { id in ordered.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
        return (index, ordered.count)
    }

    var selectedClip: VlogClip? {
        guard let selectedClipID else { return nil }
        return project.clips.first { $0.id == selectedClipID }
    }

    /// Selects a clip by identity. Ignores ids that are not part of this project; never mutates the
    /// persisted project and never touches thumbnail state.
    func select(_ clipID: UUID) {
        // Not a mutation, but a locked or in-flight timeline keeps its selection (the outcome sets it); so does an
        // open edit mode, which belongs to its Clip.
        guard reconciliation == nil, !isCommittingMutation, !isAcquiringClips, editSession == nil,
              project.clips.contains(where: { $0.id == clipID }) else { return }
        selectedClipID = clipID
    }

    // MARK: - Reorder (STEP 9)

    /// Enters reorder mode for `clipID` after the long press: the Clip is lifted and selected, the
    /// preview order starts equal to the committed order. Refused (false) for unknown clips, while a
    /// commit is in flight, or while another Clip is already lifted.
    @discardableResult
    func beginReorder(clipID: UUID) -> Bool {
        guard !isMutationBlocked, project.clips.contains(where: { $0.id == clipID }) else { return false }
        draggingClipID = clipID
        previewOrder = project.clips.map(\.id)
        selectedClipID = clipID
        reorderActivationCount += 1
        return true
    }

    /// Moves the lifted Clip to `index` in the preview order only. Repository untouched.
    func previewReorder(toIndex index: Int) {
        guard let draggingClipID, var order = previewOrder, let from = order.firstIndex(of: draggingClipID) else { return }
        let to = min(max(index, 0), order.count - 1)
        guard from != to else { return }
        order.remove(at: from)
        order.insert(draggingClipID, at: to)
        previewOrder = order
    }

    /// Index of the lifted Clip in the preview order, or nil when nothing is lifted.
    var dragTargetIndex: Int? {
        guard let draggingClipID, let previewOrder else { return nil }
        return previewOrder.firstIndex(of: draggingClipID)
    }

    /// Drops the lifted Clip: commits the preview order through the single reorder path when it
    /// differs from the committed order; a drop at the original position writes nothing. The drag preview
    /// ends at once and the dropped order is HELD for display only (`pendingDropOrder`) until the save's
    /// outcome is applied: `completed` adopts it without a visible move, every other outcome shows the last
    /// confirmed order again. Nothing is published before `completed`. Selection stays on the dropped Clip
    /// either way. Synchronous so the gesture can settle at once onto the held slot: the in-flight flag and
    /// the hold are set here, before the returned task awaits the gate.
    @discardableResult
    func commitReorder() -> Task<Bool, Never>? {
        guard let clipID = draggingClipID, let index = dragTargetIndex else { return nil }
        draggingClipID = nil
        previewOrder = nil
        guard !isMutationBlocked, let updated = reordered(clipID: clipID, toIndex: index) else { return nil }
        isCommittingMutation = true
        pendingDropOrder = updated.clips.map(\.id)
        return Task { await runReservedEdit(updated, selecting: clipID, transition: .push(.reorder), label: "reorder") }
    }

    /// Abandons the drag (gesture cancelled, interruption, screen left): the committed order is
    /// simply shown again; nothing was written. Selection stays on the Clip.
    func cancelReorder() {
        draggingClipID = nil
        previewOrder = nil
    }

    /// The accessibility move actions are offered only while a mutation could start: while an edit is in flight
    /// (including a held drop order, whose displayed positions differ from the committed ones), a drag, an
    /// acquisition or a reconciliation lock, neither action is exposed.
    func canMoveEarlier(_ clipID: UUID) -> Bool {
        guard !isMutationBlocked, let index = project.clips.firstIndex(where: { $0.id == clipID }) else { return false }
        return index > 0
    }

    func canMoveLater(_ clipID: UUID) -> Bool {
        guard !isMutationBlocked, let index = project.clips.firstIndex(where: { $0.id == clipID }) else { return false }
        return index < project.clips.count - 1
    }

    /// Non-drag accessibility reorder: index N → N-1 through the same commit path as a drop.
    /// Returns the new 1-based position once the save is `completed`, nil when refused or not saved.
    @discardableResult
    func moveClipEarlier(id clipID: UUID) async -> Int? {
        guard canMoveEarlier(clipID), let index = project.clips.firstIndex(where: { $0.id == clipID }) else { return nil }
        return await reorder(clipID: clipID, toIndex: index - 1) ? index : nil
    }

    /// Non-drag accessibility reorder: index N → N+1 through the same commit path as a drop.
    @discardableResult
    func moveClipLater(id clipID: UUID) async -> Int? {
        guard canMoveLater(clipID), let index = project.clips.firstIndex(where: { $0.id == clipID }) else { return nil }
        return await reorder(clipID: clipID, toIndex: index + 1) ? index + 2 : nil
    }

    /// The one reorder path (drag drop and accessibility actions both end here): the new order is
    /// computed on a copy (`VlogProject.reorderClip` normalises `sortOrder` 0…n-1); the same order writes
    /// nothing; otherwise it is committed through the gated edit path.
    @discardableResult
    private func reorder(clipID: UUID, toIndex index: Int) async -> Bool {
        guard !isMutationBlocked, let updated = reordered(clipID: clipID, toIndex: index) else { return false }
        return await runEdit(updated, selecting: clipID, transition: .push(.reorder), label: "reorder")
    }

    /// The committed Project with `clipID` moved to `index`, or nil when invalid or unchanged.
    private func reordered(clipID: UUID, toIndex index: Int) -> VlogProject? {
        var updated = project
        do { try updated.reorderClip(id: clipID, toIndex: index) } catch { return nil }
        return updated.clips.map(\.id) != project.clips.map(\.id) ? updated : nil
    }

    // MARK: - Delete (STEP 10, ADR-021)

    /// Logically deletes the selected Clip: it leaves the active timeline at once, the Total drops,
    /// selection falls to the Clip now at its position (else the previous one, else none) and the
    /// edit enters the session history. Metadata and media stay durable (pending deletion). Nothing
    /// is hidden unless the pending-deletion state was written and read back.
    @discardableResult
    func deleteSelectedClip() async -> Bool {
        guard let clipID = selectedClipID else { return false }
        return await deleteClip(id: clipID)
    }

    @discardableResult
    func deleteClip(id clipID: UUID) async -> Bool {
        guard !isMutationBlocked, let index = project.clips.firstIndex(where: { $0.id == clipID }) else { return false }
        var updated = project
        do { try updated.deleteClip(id: clipID) } catch { return false }
        let selection: UUID?
        if selectedClipID == clipID {
            selection = updated.clips.indices.contains(index) ? updated.clips[index].id : updated.clips.last?.id
        } else {
            selection = selectedClipID
        }
        return await runEdit(updated, selecting: selection, transition: .push(.delete), label: "delete")
    }

    // MARK: - Add Clips (ADR-037)

    /// "+": system picker → transfer → validate ALL → materialise ALL into this Project's media
    /// directory → append after the last active Clip in picker order → one autosave + read-back →
    /// ONE history entry → first added Clip selected. Cancel and every failure leave the Project,
    /// history, selection and existing media untouched; files this operation created are removed
    /// again when the failure precedes the save attempt, and preserved after it (ADR-050 050-D D8.0).
    /// Returns the number of Clips added (0 on cancel / failure).
    @discardableResult
    func addClips() async -> Int {
        guard let acquisition, canAddClips else { return 0 }
        acquisitionMode = .add
        defer { acquisitionMode = nil }
        return await acquireAndCommit(using: acquisition, replacing: nil, failure: .addFailed)?.count ?? 0
    }

    // MARK: - Replace (STEP 13, ADR-040)

    /// `클립 교체` on the selected, structurally unavailable Clip B: system picker (exactly ONE
    /// video) → transfer → validate → materialise ONE new Clip D into this Project's media directory
    /// → `VlogProject.replaceClip` (B becomes durable pending, D takes B's exact logical index with a
    /// NEW identity, `.imported`, trim reset, no framing) → one autosave + read-back → ONE `.replace`
    /// history entry → D selected. Cancel and every failure leave B, the Project, history, selection
    /// and existing media exactly as before; a D file created before a failure that precedes the save
    /// attempt is removed at once, and preserved after a save attempt. Undo / Redo of the entry go
    /// through the general history (B ↔ D swap identities, no picker, no copy). Returns the new Clip's
    /// id on success.
    @discardableResult
    func replaceSelectedClip() async -> UUID? {
        guard let acquisition, let targetID = selectedClipID, canReplaceSelectedClip else { return nil }
        acquisitionMode = .replace(targetID)
        defer { acquisitionMode = nil }
        return await acquireAndCommit(using: acquisition, replacing: targetID, failure: .replaceFailed)?.first?.id
    }

    /// The one acquisition path Add and Replace share (ADR-037 / ADR-040): workspace → selector
    /// session → reserve guard + validation, all OUTSIDE the lifecycle gate (the workspace is
    /// protected by the store's live-workspace registry) → then, INSIDE the shared lifecycle gate:
    /// prior check → materialise → the inner commit. The in-flight flag (navigation lock) is set before
    /// the gate is awaited. The workspace is always discarded here. Returns the committed new Clips
    /// (picker order), or nil on cancel / failure.
    private func acquireAndCommit(using acquisition: EditorClipAcquisition, replacing targetID: UUID?, failure: ProjectEditorMessage) async -> [VlogClip]? {
        if let services = acquisition.importServices {
            return await acquireAndImport(using: acquisition, services: services, replacing: targetID, failure: failure)
        }
        guard let workspace = try? await acquisition.mediaStore.beginWorkspace() else {
            editorMessage = failure
            return nil
        }
        var committed: [VlogClip]?
        if let validated = await selectAndValidate(using: acquisition, workspace: workspace, selectionLimit: targetID == nil ? nil : 1, failure: failure) {
            let base = project, baseSelection = selectedClipID
            isCommittingMutation = true
            committed = await lifecycle.withExclusiveAccess {
                await materializeAndCommit(validated, using: acquisition, base: base, baseSelection: baseSelection, replacing: targetID, failure: failure)
            }
            isCommittingMutation = false
        }
        await acquisition.mediaStore.discard(workspace)
        return committed
    }

    // MARK: - Phase 6 Add / Replace (2026-10-06; D7b, Editor decisions 1–3)

    /// Phase 6 Add / Replace: selection with C0 / C0a → preflight (inclusive 1.0–5.0 s; per-item exclusion for Add, a
    /// single candidate for Replace) → excluded copies removed → `ImportRetryController` (C1, preparation + C2, C3, one
    /// `update`, observation, classification; CR on Retry). Every mutation, selection, drag and Back stay blocked from
    /// selection until the operation's terminal processing, Retry waits included; the last confirmed timeline stays
    /// visible until `completed`. Returns the new Clips when the FIRST attempt completed (a later Retry applies its
    /// result the same way, through the settlement).
    private func acquireAndImport(using acquisition: EditorClipAcquisition, services: ImportFlowServices, replacing targetID: UUID?,
                                  failure: ProjectEditorMessage) async -> [VlogClip]? {
        let projectID = project.id
        // Route identity and activity are captured when the operation starts (before the picker), so a route removed
        // at any later point — picker transfer, preflight, attempt or Retry wait — is seen by this operation, and the
        // Editor-exit cleanup waits for it (decision 3). Ordinary picker presentation does not change the path.
        let isRouteLive = acquisition.makeRouteProbe?(projectID) ?? { true }
        let activity = acquisition.importActivity
        // A route removed while the picker is still up cancels that untransferred session (its host view is gone and may
        // never report dismissal), so the operation — and the Editor-exit cleanup waiting for it — cannot stall.
        let selector = acquisition.mediaSelector
        let token = activity?.begin(projectID: projectID, presenter: importPresenter, onRouteRemoved: { [weak selector, weak self] in
            if !isRouteLive() {
                selector?.cancelPendingSelection()
                self?.rangeSelection?.cancel()
            }
        })
        func finish(_ workspace: ProjectMediaWorkspace?, _ message: ProjectEditorMessage?) async {
            if let workspace { await services.store.discard(workspace) }
            isCommittingMutation = false
            if let token { activity?.end(token) }
            if let message, isRouteLive() { editorMessage = message }   // late UI on a removed route is suppressed
        }
        guard let workspace = try? await services.store.beginWorkspace() else {
            await finish(nil, failure)
            return nil
        }
        let sources: [SelectedVideoSource]
        switch await acquisition.mediaSelector.selectVideos(into: workspace, store: services.store, admission: acquisition.storageGate,
                                                            selectionLimit: targetID == nil ? nil : 1) {
        case .cancelled:
            await finish(workspace, nil)
            return nil
        case .insufficientStorage:
            await finish(workspace, .addImportStorageInsufficient)
            return nil
        case .failed:
            await finish(workspace, failure)
            return nil
        case .selected(let selected):
            sources = selected
        }
        // A late picker result never starts an operation on a removed route: its transferred (Mellow-owned) copies go
        // with the workspace.
        guard isRouteLive() else {
            await finish(workspace, nil)
            return nil
        }
        // Cardinality is the model's rule, not the picker's: Replace needs exactly one source.
        guard !sources.isEmpty, targetID == nil || sources.count == 1 else {
            await finish(workspace, sources.isEmpty ? nil : failure)
            return nil
        }

        // From here the operation blocks the Editor (selection is already blocked while the picker transfers).
        isCommittingMutation = true
        func finishEarly(_ message: ProjectEditorMessage?) async { await finish(workspace, message) }
        let candidates = sources.map { ImportCandidate(url: $0.url) }
        let preflight: ImportSelectionPreflightOutcome
        do {
            preflight = try await services.preflight.run(candidates, context: targetID != nil || candidates.count == 1 ? .singleCandidate : .multipleItems)
        } catch {
            MellowLog.app.error("Project editor import preflight failed: \(String(describing: error), privacy: .public)")
            await finishEarly(failure)
            return nil
        }
        for excluded in preflight.excluded where await !services.store.removeWorkspaceFile(excluded.candidate.url, in: workspace) {
            MellowLog.app.error("Project editor excluded source could not be removed; it stays with the workspace")
        }
        guard !preflight.accepted.isEmpty else {
            await finishEarly(preflight.notice.map(ProjectEditorMessage.selectionNotice))
            return nil
        }
        // ADR-058: sources longer than 5.0 s need a chosen range first. `취소` drops the whole batch (Replace: the
        // unavailable Clip stays as it is) with no change and no notice; skipped sources leave with their copies.
        var accepted = preflight.accepted
        if !preflight.rangeSelectionItems.isEmpty {
            let session = ImportRangeSelectionSession(items: preflight.rangeSelectionItems, allowsSkip: targetID == nil && candidates.count > 1)
            rangeSelection = session
            let outcome = await session.result()
            rangeSelection = nil
            guard isRouteLive(), let resolved = ImportRangeResolution.apply(outcome, to: preflight.accepted) else {
                await finishEarly(nil)
                return nil
            }
            for dropped in resolved.dropped where await !services.store.removeWorkspaceFile(dropped.candidate.url, in: workspace) {
                MellowLog.app.error("Project editor skipped source could not be removed; it stays with the workspace")
            }
            accepted = resolved.kept
            guard !accepted.isEmpty else {
                await finishEarly(targetID == nil ? preflight.notice.map(ProjectEditorMessage.selectionNotice) : nil)
                return nil
            }
        }
        var plans: [ImportCandidateID: WorkingMediaNormalizationPlan] = [:]
        do {
            for item in accepted where item.preparationPath.normalization != nil { plans[item.candidate.id] = try WorkingMediaPlanBuilder.plan(for: item) }
        } catch {
            await finishEarly(failure)
            return nil
        }
        // The route may also have gone during preflight: no attempt starts then (an attempt that already started is
        // never cancelled by route removal).
        guard isRouteLive() else {
            await finishEarly(nil)
            return nil
        }
        let base = project, baseSelection = selectedClipID
        let target: ImportAttemptTarget = targetID.map { .replaceClip(base: base, clipID: $0) } ?? .add(base: base)
        let request = ImportAttemptRequest(accepted: accepted, plans: plans, workspace: workspace, target: target)
        let normalizationIDs = accepted.filter { $0.preparationPath.normalization != nil }.map(\.candidate.id)
        let notice = targetID == nil ? preflight.notice : nil
        var committed: [VlogClip]?
        var firstAttemptReturned = false
        // Ownership of the workspace passes to the controller here.
        await importPresenter.run(
            controller: ImportRetryController(coordinator: services.attempts, workspaces: services.store, request: request),
            normalizationIDs: normalizationIDs, isRouteLive: isRouteLive,
            onSettle: { [weak self] settlement, live in
                let clips = self?.applyImport(settlement, base: base, baseSelection: baseSelection, replacing: targetID,
                                              notice: notice, failure: failure, live: live)
                committed = clips
                // A success reached through a later `다시 시도` is announced like a first-attempt success.
                if firstAttemptReturned, live, let clips, !clips.isEmpty {
                    self?.completedRetryImport = EditorImportCompletion(replaced: targetID != nil, count: clips.count)
                }
            },
            onIdle: { [weak self] in
                self?.isCommittingMutation = false
                if let token { activity?.end(token) }
            })
        firstAttemptReturned = true
        return committed
    }

    /// Applies one terminal settlement of an Editor import. `completed` (also after a thrown save confirmed by
    /// evidence) adopts the confirmed Project, selection and exactly ONE history entry together, then — Add only, when
    /// the route is live — the one exclusion notice. Uncertain saves lock the Editor (P2). Late UI on a removed route is
    /// suppressed (the confirmed state is still adopted; nothing is undone).
    private func applyImport(_ settlement: ImportOperationSettlement, base: VlogProject, baseSelection: UUID?, replacing targetID: UUID?,
                             notice: ImportSelectionNotice?, failure: ProjectEditorMessage, live: Bool) -> [VlogClip]? {
        switch settlement {
        case .succeeded(let commit):
            guard commit.project.id == base.id else {
                if live { reconciliation = .recheckRequired }
                return nil
            }
            let selection = commit.clipIDs.first
            // State and history change together, synchronously: no observer sees one without the other.
            project = commit.project
            selectedClipID = selection
            invalidateChangedThumbnails()
            undoStack.append(EditorHistoryEntry(kind: targetID == nil ? .add : .replace,
                                                before: EditorEditState(project: base, selectedClipID: baseSelection),
                                                after: EditorEditState(project: commit.project, selectedClipID: selection)))
            redoStack.removeAll()
            if live, let notice { editorMessage = .selectionNotice(notice) }
            let byID = Dictionary(uniqueKeysWithValues: commit.project.durableClips.map { ($0.id, $0) })
            return commit.clipIDs.compactMap { byID[$0] }
        case .uncertain(let outcome):
            MellowLog.app.error("Project editor import save uncertain; media preserved")
            if live { reconciliation = Self.reconciliation(for: outcome) }   // P2: U1 / U2 lock
            return nil
        case .retainedUnresolved:
            if live { editorMessage = .cleanupUnresolved }
            return nil
        case .ended(let reason, let result, let isRetryAttempt):
            guard live else { return nil }
            switch reason {
            case .cancelled:
                break   // a successful cancel closes silently (D7a §5)
            case .targetInvalidated:
                // Decision 2 / D8.5c: a missing Project and a changed (or unreadable-at-first-admission) Project keep
                // their distinct reconciliation stops; an unreadable target at Retry admission never reaches here.
                reconciliation = Self.targetProblem(result) == .projectAbsent ? .projectMissing : .recheckRequired
            case .sourceInvalidated:
                if case .sourceInvalid = result { editorMessage = .sourceUnavailableForRetry }
                else if isRetryAttempt { editorMessage = .sourceUnavailableForRetry }
                else { editorMessage = failure }
            case .initialAdmissionRefusal:
                if case .attempted(.refused(.storage(let check))) = result, Self.isShortage(check) {
                    editorMessage = .addImportStorageInsufficient   // C1 shortage: R4 §4
                } else {
                    editorMessage = failure                          // estimate / state defect: never a shortage
                }
            case .nonRetryableFailure, .retryAdmissionDefect, .cleanupUnresolved, .notStarted, .operationEnded, .completed, .uncertainPersistence:
                editorMessage = failure
            }
            return nil
        }
    }

    private static func reconciliation(for outcome: ImportAttemptOutcome) -> EditorReconciliation {
        if case .committedUnverified = outcome { return .saveUnverified }
        return .saveIndeterminate
    }

    /// The coordinator / controller report a target problem only through these shapes (first-admission refusal,
    /// Retry-admission `targetInvalid`, the commit-time recheck); anything else is not a target problem.
    private static func targetProblem(_ result: ImportRetryResult) -> ImportAttemptTargetProblem? {
        switch result {
        case .targetInvalid(let problem): return problem
        case .attempted(.refused(.target(let problem))): return problem
        case .attempted(.failedBeforeSave(.target(let problem), _)): return problem
        default: return nil
        }
    }

    private static func isShortage(_ check: ImportBoundaryCheckResult) -> Bool {
        switch check.outcome {
        case .insufficient, .capacityUnknown: return true
        case .sufficient, .invalidEstimate, .invalidBoundaryState: return false
        }
    }

    /// Selector session (`selectionLimit` bounds the picker) → `ProjectClipAppendCoordinator.validate`.
    /// Cancel is silent; every other outcome maps to the canonical Select-Clips copy, with `failure` as
    /// the operation's generic message. Creates nothing under the Project directory.
    private func selectAndValidate(using acquisition: EditorClipAcquisition, workspace: ProjectMediaWorkspace, selectionLimit: Int?, failure: ProjectEditorMessage) async -> ProjectClipAppendCoordinator.ValidatedSources? {
        let sources: [SelectedVideoSource]
        switch await acquisition.mediaSelector.selectVideos(into: workspace, store: acquisition.mediaStore, admission: acquisition.storageGate, selectionLimit: selectionLimit) {
        case .cancelled:
            return nil
        case .insufficientStorage:
            editorMessage = .addImportStorageInsufficient
            return nil
        case .failed:
            editorMessage = failure
            return nil
        case .selected(let selected):
            sources = selected
        }
        if let selectionLimit, sources.count > selectionLimit {
            // A boundary that returned more than the session allowed: nothing was materialised yet.
            editorMessage = failure
            return nil
        }
        switch await acquisition.appender.validate(sources) {
        case .ready(let validated): return validated
        case .requiresImportPreparation(let reason): editorMessage = .addRequiresImportPreparation(reason)
        case .invalidMedia: editorMessage = .addInvalidMedia
        case .insufficientStorage: editorMessage = .addInsufficientStorage
        case .failed: editorMessage = failure
        }
        return nil
    }

    /// Runs INSIDE the lifecycle gate (never acquires it). The fresh prior state must equal this Editor's
    /// base exactly BEFORE anything is materialised; a stale, unreadable or missing Project stops here and
    /// locks the Editor. A batch that fails before the save attempt is removed again; from the save attempt
    /// on it is preserved for every non-`completed` outcome (ADR-050 050-D D8.0 / P6) — no rollback-to-
    /// workspace, no same-set Retry.
    private func materializeAndCommit(_ validated: ProjectClipAppendCoordinator.ValidatedSources, using acquisition: EditorClipAcquisition, base: VlogProject, baseSelection: UUID?, replacing targetID: UUID?, failure: ProjectEditorMessage) async -> [VlogClip]? {
        guard let prior = verifiedPriorInsideGate(base: base, label: targetID == nil ? "add" : "replace") else { return nil }
        // The Replace target is an active Clip of the verified base (and therefore of the store).
        if let targetID, !base.clips.contains(where: { $0.id == targetID }) {
            editorMessage = failure
            return nil
        }
        // Cardinality is the model's rule, not the picker's: Replace needs exactly one source.
        if targetID != nil, validated.sources.count != 1 {
            editorMessage = failure
            return nil
        }
        guard case .ready(let newClips) = await acquisition.appender.materialize(validated, for: base) else {
            editorMessage = failure
            return nil
        }
        #if DEBUG
        acquisition.debugAfterMaterialize?()
        #endif
        var updated = base
        do {
            if let targetID { try updated.replaceClip(id: targetID, with: newClips[0]) } else { try updated.appendClips(newClips) }
        } catch {
            await acquisition.appender.discard(newClips)
            editorMessage = failure
            return nil
        }
        let result = commitInsideGate(
            updated, prior: prior, base: base, baseSelection: baseSelection, selecting: newClips.first?.id,
            transition: .push(targetID == nil ? .add : .replace),
            notSaved: targetID == nil ? .addNotSaved : .replaceNotSaved,
            label: targetID == nil ? "add" : "replace"
        )
        if result == .lockedBeforeSave {
            // No save was attempted: the batch is still this operation's own (pre-save cleanup).
            await acquisition.appender.discard(newClips)
            return nil
        }
        guard result == .completed else {
            MellowLog.app.info("Project editor preserved acquired media after a non-completed save project=\(String(base.id.uuidString.prefix(8)), privacy: .public)")
            return nil
        }
        return newClips
    }

    // MARK: - Edit mode and Trim (Phase 7, B layout)

    /// `편집` is offered for the selected Clip — healthy or unavailable — whenever a mutation could start.
    var canBeginEditing: Bool { selectedClip != nil && !isMutationBlocked }
    /// `완료`: not for an unavailable Clip, not while the commit runs or the grid is unknown, not while a nested caption
    /// edit is open (its own `적용` / `취소` come first).
    var canCommitEditing: Bool {
        guard let editSession, !isCoreMutationBlocked, !editSession.isClipUnavailable, editSession.captionEditor == nil else { return false }
        return editSession.canAdjust || !editSession.hasTrimChanges
    }
    var canCancelEditing: Bool { editSession != nil && !isCommittingMutation }
    /// `삭제` in the edit mode: only without a Trim or framing draft (owner decisions 2026-12-15 / 2026-12-16).
    var canDeleteEditingClip: Bool {
        guard let editSession else { return false }
        return !editSession.hasChanges && editSession.captionEditor == nil && !isCoreMutationBlocked
    }
    var canAdjustTrim: Bool { editSession?.canAdjust == true && !isCommittingMutation }
    var canAdjustFraming: Bool { editSession?.canAdjustFraming == true && !isCommittingMutation }

    /// Opens the edit mode for the selected Clip. The caller has paused the preview first, so the selection is the
    /// Clip whose frame was on screen. Loads the Clip's frame grid and filmstrip off the Main Actor.
    @discardableResult
    func beginEditing(filmstripFrames: Int = 10, filmstripPixelSize: ClipThumbnailPixelSize = ClipThumbnailPixelSize(width: 72, height: 128)) -> Bool {
        guard canBeginEditing, let clip = selectedClip else { return false }
        let unavailable = availability(for: clip.id).isUnavailable
        let original = (!unavailable && clip.acceptedEditableEnd != nil)
            ? ClipTrimSelection(start: clip.trimStart, end: clip.trimStart + clip.trimDuration) : nil
        var session = ClipEditSession(clipID: clip.id, isClipUnavailable: unavailable, original: original, selection: original)
        session.originalFraming = clip.framing
        session.framing = clip.framing
        session.originalCaptions = clip.captions
        session.captions = clip.captions
        trimFilmstrip = []
        clearFramingFrame()
        trimMediaTask?.cancel()
        guard !unavailable else {
            editSession = session
            return true
        }
        let orientation = project.orientation
        guard let trimMedia else {
            // Unit tests without a media boundary: the default 30 fps grid and a 1080 × 1920 presentation.
            if let editableEnd = clip.acceptedEditableEnd, original != nil {
                session.grid = try? ClipTrimGrid(frameDuration: try MediaTime(value: 1, timescale: 30), editableEnd: editableEnd)
            }
            session.framingGeometry = ClipFramingGeometry(sourceSize: CGSize(width: 1080, height: 1920), orientation: orientation)
            editSession = session
            return true
        }
        editSession = session
        let sessionID = session.id
        let editableEnd = original != nil ? clip.acceptedEditableEnd : nil
        trimMediaTask = Task { [weak self] in
            let size = try? await trimMedia.presentationSize(for: clip)
            guard !Task.isCancelled else { return }
            self?.applyFramingGeometry(size.flatMap { ClipFramingGeometry(sourceSize: $0, orientation: orientation) }, sessionID: sessionID)
            guard let editableEnd else { return }
            let grid: ClipTrimGrid?
            do { grid = try ClipTrimGrid(frameDuration: try await trimMedia.frameDuration(for: clip), editableEnd: editableEnd) } catch { grid = nil }
            guard !Task.isCancelled else { return }
            self?.applyTrimGrid(grid, sessionID: sessionID)
            let frames = (try? await trimMedia.filmstrip(for: clip, through: editableEnd, count: filmstripFrames, maximumPixelSize: filmstripPixelSize)) ?? []
            guard !Task.isCancelled else { return }
            self?.applyFilmstrip(frames, sessionID: sessionID)
        }
        return true
    }

    /// A presentation-size result is applied only to the session it was loaded for.
    func applyFramingGeometry(_ geometry: ClipFramingGeometry?, sessionID: UUID) {
        guard editSession?.id == sessionID else { return }
        if let geometry { editSession?.framingGeometry = geometry } else { editSession?.framingFailed = true }
    }

    // MARK: Framing (Phase 7, Option C-1)

    /// Switches the tool; every part of the draft is kept.
    func selectEditTool(_ tool: ClipEditTool) {
        guard let session = editSession, !isCommittingMutation, session.captionEditor == nil else { return }
        if tool == .captions, !session.canEditCaptions { return }
        editSession?.tool = tool
    }

    /// The crop moved to `rect` (presentation pixels) by a direct manipulation; stored clamped, as metadata.
    func setCropRect(_ rect: CGRect) {
        guard canAdjustFraming, let geometry = editSession?.framingGeometry else { return }
        editSession?.framing = geometry.framing(for: rect)
    }

    /// `초기화`: the draft framing returns to the default centred Fill + Crop. The Trim draft is untouched and
    /// nothing is saved until `완료`.
    func resetFraming() {
        guard canAdjustFraming, editSession?.canResetFraming == true else { return }
        editSession?.framing = nil
    }

    /// The whole oriented frame at `time` for the Framing editor (latest request wins; a result for another
    /// session or time is dropped).
    func loadFramingFrame(at time: CMTime, maximumPixelSize: ClipThumbnailPixelSize) {
        guard let session = editSession, session.canAdjustFraming, let trimMedia,
              let clip = project.clips.first(where: { $0.id == session.clipID }) else { return }
        if let framingFrameTime, framingFrame != nil, CMTimeCompare(framingFrameTime, time) == 0 { return }
        framingFrameTask?.cancel()
        framingFrameTime = time
        let sessionID = session.id
        framingFrameTask = Task { [weak self] in
            guard let image = try? await trimMedia.frame(for: clip, at: time, maximumPixelSize: maximumPixelSize),
                  !Task.isCancelled else { return }
            guard let self, self.editSession?.id == sessionID, let current = self.framingFrameTime,
                  CMTimeCompare(current, time) == 0 else { return }
            self.framingFrame = image
        }
    }

    private func clearFramingFrame() {
        framingFrameTask?.cancel()
        framingFrameTask = nil
        framingFrameTime = nil
        framingFrame = nil
    }

    /// A grid result is applied only to the session it was loaded for.
    func applyTrimGrid(_ grid: ClipTrimGrid?, sessionID: UUID) {
        guard editSession?.id == sessionID else { return }
        if let grid { editSession?.grid = grid } else { editSession?.gridFailed = true }
    }

    func applyFilmstrip(_ frames: [CGImage], sessionID: UUID) {
        guard editSession?.id == sessionID else { return }
        trimFilmstrip = frames
    }

    /// The start handle dragged toward `seconds` (Clip media time): the draft moves to the nearest allowed frame.
    func moveTrimStart(toSeconds seconds: Double) {
        guard canAdjustTrim, let session = editSession, let grid = session.grid, let selection = session.selection,
              let start = ClipTrimPolicy.start(near: seconds, end: selection.end, grid: grid) else { return }
        editSession?.selection = ClipTrimSelection(start: start, end: selection.end)
    }

    /// The end handle dragged toward `seconds` (Clip media time).
    func moveTrimEnd(toSeconds seconds: Double) {
        guard canAdjustTrim, let session = editSession, let grid = session.grid, let selection = session.selection,
              let end = ClipTrimPolicy.end(near: seconds, start: selection.start, grid: grid) else { return }
        editSession?.selection = ClipTrimSelection(start: selection.start, end: end)
    }

    /// VoiceOver increment / decrement of a handle: one step is the grid distance that first reaches 0.1 s.
    func adjustTrimStart(by steps: Int) {
        guard let session = editSession, let grid = session.grid, let selection = session.selection else { return }
        moveTrimStart(toSeconds: selection.start.seconds + Double(steps) * ClipTrimPolicy.adjustmentStep(for: grid))
    }

    func adjustTrimEnd(by steps: Int) {
        guard let session = editSession, let grid = session.grid, let selection = session.selection else { return }
        moveTrimEnd(toSeconds: selection.end.seconds + Double(steps) * ClipTrimPolicy.adjustmentStep(for: grid))
    }

    // MARK: Captions (Phase 7 Simple Clip Text, ADR-056)

    /// The committed captions shown over the full preview: those of the Clip on screen (the preview's presentation-
    /// timed active Clip), so they change with the video frame, including to none. Empty for an unknown Clip.
    func presentedCaptions(activeClipID: UUID?) -> [ClipCaption] {
        guard let activeClipID else { return [] }
        return project.clips.first { $0.id == activeClipID }?.captions ?? []
    }

    var canAdjustCaptions: Bool { editSession?.canEditCaptions == true && !isCommittingMutation }

    /// The committed captions of the Clip immediately before the edited one in the active order (empty for the first).
    var previousClipCaptions: [ClipCaption] {
        guard let session = editSession, let index = project.clips.firstIndex(where: { $0.id == session.clipID }), index > 0 else { return [] }
        return project.clips[index - 1].captions
    }

    /// `이전 클립 자막 복사`: only while the edited Clip has no caption draft and the previous Clip has captions.
    var canCopyPreviousCaptions: Bool {
        guard canAdjustCaptions, let session = editSession, session.captionEditor == nil, session.captions.isEmpty else { return false }
        return !previousClipCaptions.isEmpty
    }

    /// A deep copy of the previous Clip's captions under fresh identities, into the draft only (never linked, never
    /// overwriting: offered only while the draft is empty). Returns how many were copied.
    @discardableResult
    func copyPreviousCaptions() -> Int {
        guard canCopyPreviousCaptions else { return 0 }
        let copies = previousClipCaptions.map { $0.copiedWithNewIdentity() }
        editSession?.captions = copies
        return copies.count
    }

    /// `+ 자막 추가`: a nested editor for a new caption, at the first free B-1 level, horizontally centred.
    func beginNewCaption() {
        guard canAdjustCaptions, let session = editSession, session.captionEditor == nil else { return }
        let level = ClipCaptionPolicy.newCaptionLevel(avoiding: session.captions)
        let placement = ClipCaptionPlacement(centerX: 0.5, centerY: level, alignX: .centre, alignY: level == 0.5 ? .centre : nil)
        editSession?.captionEditor = CaptionEditorDraft(captionID: UUID(), original: nil, text: "", style: .standard, placement: placement)
    }

    /// Opens the nested editor for an existing caption of the draft.
    func beginEditingCaption(id: UUID) {
        guard canAdjustCaptions, let session = editSession, session.captionEditor == nil,
              let caption = session.captions.first(where: { $0.id == id }) else { return }
        editSession?.captionEditor = CaptionEditorDraft(captionID: id, original: caption, text: caption.text,
                                                        style: caption.style, placement: caption.placement)
    }

    func updateCaptionText(_ text: String) {
        guard editSession?.captionEditor != nil else { return }
        editSession?.captionEditor?.text = text
        editSession?.captionEditor?.showsEmptyNotice = false
    }

    func updateCaptionStyle(_ style: ClipCaptionStyle) {
        guard editSession?.captionEditor != nil else { return }
        editSession?.captionEditor?.style = style
    }

    /// `불투명도` (ADR-056 Revision 2): the edited caption's whole-caption opacity, clamped to 10–100 %.
    func updateCaptionOpacity(_ opacity: Int) {
        guard editSession?.captionEditor != nil else { return }
        let value = min(max(opacity, ClipCaptionOpacity.minimum), ClipCaptionOpacity.full)
        guard editSession?.captionEditor?.style.opacity != value else { return }
        editSession?.captionEditor?.style.opacity = value
    }

    func setCaptionOpacityAdjusting(_ adjusting: Bool) {
        guard editSession?.captionEditor != nil, editSession?.captionEditor?.isAdjustingOpacity != adjusting else { return }
        editSession?.captionEditor?.isAdjustingOpacity = adjusting
    }

    /// `글자 크기` (ADR-056 Revision 4): the edited caption's slider level, clamped to 0…1000. Only the level is kept —
    /// the placement stays as the user left it, so a caption pushed toward the centre by a large size returns to its
    /// spot when made smaller again.
    func updateCaptionSize(_ level: Int) {
        guard editSession?.captionEditor != nil else { return }
        let size = ClipCaptionSize(level: level)
        guard editSession?.captionEditor?.style.size != size else { return }
        editSession?.captionEditor?.style.size = size
    }

    func setCaptionSizeAdjusting(_ adjusting: Bool) {
        guard editSession?.captionEditor != nil, editSession?.captionEditor?.isAdjustingSize != adjusting else { return }
        editSession?.captionEditor?.isAdjustingSize = adjusting
    }

    func updateCaptionPlacement(_ placement: ClipCaptionPlacement) {
        guard editSession?.captionEditor != nil, placement.isValid else { return }
        editSession?.captionEditor?.placement = placement
    }

    func selectCaptionCategory(_ category: CaptionStyleCategory) {
        editSession?.captionEditor?.category = category
    }

    /// Nested `적용`: the text is trimmed and must not be empty; the caption enters (or replaces its row in) the draft
    /// list and the editor closes. Nothing is saved. Returns false (with the inline notice) for empty text.
    @discardableResult
    func applyCaptionEditor() -> Bool {
        guard let editor = editSession?.captionEditor else { return false }
        guard let text = ClipCaptionPolicy.normalizedText(editor.text) else {
            editSession?.captionEditor?.showsEmptyNotice = true
            return false
        }
        let caption = ClipCaption(id: editor.captionID, text: text, style: editor.style, placement: editor.placement)
        if let index = editSession?.captions.firstIndex(where: { $0.id == caption.id }) {
            editSession?.captions[index] = caption
        } else {
            editSession?.captions.append(caption)
        }
        editSession?.captionEditor = nil
        return true
    }

    /// Nested `취소`: only this caption's change is dropped.
    func cancelCaptionEditor() {
        editSession?.captionEditor = nil
    }

    /// One caption removed from the draft (the view confirms first). Nothing is saved.
    func deleteCaption(id: UUID) {
        guard canAdjustCaptions, editSession?.captionEditor == nil else { return }
        editSession?.captions.removeAll { $0.id == id }
    }

    /// `취소`: the whole draft is discarded; nothing was written.
    func cancelEditing() {
        guard canCancelEditing else { return }
        endEditSession()
    }

    /// `완료`: an unchanged draft just closes (no save, no history); a changed one commits ONCE through the gated
    /// edit path as one `.trim` history entry. `completed` closes the edit mode; a save that is known not to have
    /// happened keeps it open with its draft (the message says so); a reconciliation lock closes it.
    @discardableResult
    func commitEditing() async -> Bool {
        guard canCommitEditing, let session = editSession else { return false }
        guard session.hasChanges else {
            endEditSession()
            return true
        }
        let trims = session.hasTrimChanges, reframes = session.hasFramingChanges, recaptions = session.hasCaptionChanges
        var updated = project
        do {
            if trims, let selection = session.selection {
                try updated.trimClip(id: session.clipID, start: selection.start, duration: selection.duration)
            }
            if reframes {
                let framing = session.framingGeometry.map { $0.framing(for: $0.rect(for: session.framing)) } ?? session.framing
                try updated.reframeClip(id: session.clipID, framing: framing)
            }
            if recaptions {
                try updated.recaptionClip(id: session.clipID, captions: session.captions)
            }
        } catch {
            editorMessage = .changesNotSaved
            return false
        }
        let kinds = session.changedKinds
        let kind: EditorHistoryEntry.Kind = kinds.count == 1 ? kinds[0] : .clipEdit
        let completed: Bool
        switch kind {
        case .clipEdit: completed = await runEdit(updated, selecting: session.clipID, transition: .push(kind), label: "clip edit")
        case .framing: completed = await runEdit(updated, selecting: session.clipID, transition: .push(kind), label: "framing")
        case .captions: completed = await runEdit(updated, selecting: session.clipID, transition: .push(kind), label: "captions")
        default: completed = await runEdit(updated, selecting: session.clipID, transition: .push(kind), label: "trim")
        }
        if completed || reconciliation != nil, editSession?.id == session.id { endEditSession() }
        return completed
    }

    /// `삭제` in the edit mode (no draft): the edit mode closes and the Clip is deleted exactly like before (no
    /// confirmation, Undo restores it).
    @discardableResult
    func deleteEditingClip() async -> Bool {
        guard canDeleteEditingClip, let clipID = editSession?.clipID else { return false }
        endEditSession()
        return await deleteClip(id: clipID)
    }

    private func endEditSession() {
        trimMediaTask?.cancel()
        trimMediaTask = nil
        editSession = nil
        trimFilmstrip = []
        clearFramingFrame()
    }

    // MARK: - Sound (ADR-057)

    /// `소리` is available whenever the Editor could start an edit and the Project has a Clip.
    var canBeginSound: Bool { !project.clips.isEmpty && !isMutationBlocked }
    var canApplySound: Bool { soundSession != nil && !isCoreMutationBlocked }
    var canCancelSound: Bool { soundSession != nil && !isCoreMutationBlocked }

    /// Opens the Sound screen for the whole Project, starting at the selected Clip; nothing changes until `적용`.
    @discardableResult
    func beginSound() -> Bool {
        guard canBeginSound else { return false }
        if selectedClipID == nil { selectedClipID = project.clips.first?.id }
        soundSession = SoundEditSession(clips: project.clips, music: project.music)
        return true
    }

    /// The draft original sound volume of `clipID` (the Clip a slider drag began on, even if playback moved on).
    func setSoundClipVolume(_ volume: Int, for clipID: UUID) {
        guard var session = soundSession, session.clipVolumes[clipID] != nil else { return }
        let clamped = min(max(volume, 0), 100)
        session.clipVolumes[clipID] = clamped
        if clamped > 0 { session.restoreClipVolumes[clipID] = clamped }
        soundSession = session
    }

    /// Speaker button: 0 %, or back to the last non-zero volume.
    func toggleSoundClipMute(_ clipID: UUID) {
        guard let session = soundSession, let current = session.clipVolumes[clipID] else { return }
        setSoundClipVolume(current > 0 ? 0 : (session.restoreClipVolumes[clipID] ?? AudioVolume.originalDefault), for: clipID)
    }

    func setSoundMusicVolume(_ volume: Int) {
        guard var session = soundSession, session.musicTrackID != nil else { return }
        let clamped = min(max(volume, 0), 100)
        session.musicVolume = clamped
        if clamped > 0 { session.restoreMusicVolume = clamped }
        soundSession = session
    }

    func toggleSoundMusicMute() {
        guard let session = soundSession, session.musicTrackID != nil else { return }
        setSoundMusicVolume(session.musicVolume > 0 ? 0 : session.restoreMusicVolume)
    }

    /// Picker choice (nil = `음악 없음`). Choosing music for a draft without any starts at `AudioVolume.musicInitial` (50 %); switching tracks keeps
    /// the chosen volume.
    func chooseSoundMusic(_ trackID: String?) {
        guard var session = soundSession else { return }
        if let trackID {
            guard BundledMusicCatalog.track(id: trackID) != nil || trackID == session.originalMusic?.trackID else { return }
            if session.musicTrackID == nil {
                session.musicVolume = AudioVolume.musicInitial
                session.restoreMusicVolume = AudioVolume.musicInitial
            }
        }
        session.musicTrackID = trackID
        soundSession = session
    }

    func setSoundRepeats(_ repeats: Bool) {
        guard var session = soundSession else { return }
        session.repeatsCurrentClip = repeats
        soundSession = session
    }

    /// `취소`: the whole Sound draft is dropped; nothing was written.
    func cancelSound() {
        guard canCancelSound else { return }
        soundSession = nil
    }

    /// `적용`: an unchanged draft (or one changed and changed back) closes without a save or a history entry; otherwise
    /// ONE gated save of every Clip volume and the music together, ONE `.sound` history entry. A save known not to
    /// have happened keeps the screen open with its draft; a reconciliation lock closes it.
    @discardableResult
    func applySound() async -> Bool {
        guard canApplySound, let session = soundSession else { return false }
        guard session.hasChanges else {
            soundSession = nil
            return true
        }
        var updated = project
        do {
            let changed = session.clipVolumes.filter { session.originalClipVolumes[$0.key] != $0.value }
            try updated.setAudio(clipVolumes: changed, music: session.music)
        } catch {
            editorMessage = .changesNotSaved
            return false
        }
        let completed = await runEdit(updated, selecting: selectedClipID, transition: .push(.sound), label: "sound")
        if completed || reconciliation != nil, soundSession?.id == session.id { soundSession = nil }
        return completed
    }

    // MARK: - Stages (ADR-059)

    /// `다음` on `영상 편집`: the Project needs a Clip and no other edit may be open or in flight.
    var canAdvanceFromVideo: Bool { stage == .video && !project.clips.isEmpty && !isMutationBlocked }
    /// `이전` / `다음` on `소리 편집` (the draft is applied first) and `이전` on `최종 확인`.
    var canLeaveSound: Bool { stage == .sound && canApplySound }
    var canLeaveReview: Bool { stage == .review && !isCoreMutationBlocked }

    /// `영상 편집` → `소리 편집`: opens the Sound draft from the committed values. Writes nothing.
    @discardableResult
    func advanceToSound() -> Bool {
        guard canAdvanceFromVideo else { return false }
        guard beginSound() else { return false }
        stage = .sound
        return true
    }

    /// `이전` (to `영상 편집`) or `다음` (to `최종 확인`) on `소리 편집`: the draft is applied first — a changed one is ONE
    /// save and ONE `.sound` history entry, an unchanged one (or one changed back) writes nothing. A save known not to
    /// have happened keeps the stage and its draft (recoverable message); a reconciliation lock returns to `영상 편집`.
    @discardableResult
    func leaveSound(to target: EditorStage) async -> Bool {
        guard canLeaveSound, target != .sound else { return false }
        let applied = await applySound()
        if applied {
            stage = target
        } else if reconciliation != nil {
            soundSession = nil
            stage = .video
        }
        return applied
    }

    /// `이전` on `최종 확인`: back to `소리 편집` with a fresh draft of the committed (preserved) values.
    @discardableResult
    func returnFromReview() -> Bool {
        guard canLeaveReview, !project.clips.isEmpty else { return false }
        stage = .video
        guard beginSound() else {
            stage = .review
            return false
        }
        stage = .sound
        return true
    }

    // MARK: - Order tool (ADR-059)

    var canBeginOrdering: Bool { project.clips.count > 1 && selectedClip != nil && !isMutationBlocked }

    /// `순서`: starts a draft for the selected Clip at its current position. Writes nothing.
    @discardableResult
    func beginOrdering() -> Bool {
        guard canBeginOrdering, let id = selectedClipID, let index = project.clips.firstIndex(where: { $0.id == id }) else { return false }
        orderDraft = ClipOrderDraft(clipID: id, originalIndex: index, destination: index)
        return true
    }

    /// The draft order (the moving Clip at its destination), for display only.
    var orderDraftClips: [VlogClip] {
        guard let draft = orderDraft, let index = project.clips.firstIndex(where: { $0.id == draft.clipID }) else { return orderedClips }
        var clips = project.clips
        let moving = clips.remove(at: index)
        clips.insert(moving, at: min(max(draft.destination, 0), clips.count))
        return clips
    }

    func setOrderDestination(_ index: Int) {
        guard var draft = orderDraft else { return }
        draft.destination = min(max(index, 0), project.clips.count - 1)
        orderDraft = draft
    }

    func moveOrderDraft(by offset: Int) {
        guard let draft = orderDraft else { return }
        setOrderDestination(draft.destination + offset)
    }

    func cancelOrdering() {
        guard !isCoreMutationBlocked else { return }
        orderDraft = nil
    }

    /// `완료`: an unchanged draft closes without a save; otherwise ONE reorder through the shared path (one `.reorder`
    /// history entry). A save known not to have happened keeps the draft open.
    @discardableResult
    func commitOrdering() async -> Bool {
        guard let draft = orderDraft, !isCoreMutationBlocked else { return false }
        guard draft.hasChanges, let updated = reordered(clipID: draft.clipID, toIndex: draft.destination) else {
            orderDraft = nil
            return true
        }
        let completed = await runEdit(updated, selecting: draft.clipID, transition: .push(.reorder), label: "reorder")
        if completed || reconciliation != nil { orderDraft = nil }
        return completed
    }

    // MARK: - Undo / Redo (ADR-038)

    /// Reverses the most recent successful edit: its BEFORE state (clip sets + selection) is
    /// re-applied to the current Project as a new save. Only a `completed` save moves the entry to the
    /// Redo stack (with the state, in one step); otherwise state and stacks are unchanged.
    @discardableResult
    func undo() async -> Bool {
        guard canUndo, let entry = undoStack.last else { return false }
        guard let target = restoredState(entry.before, failure: .undoFailed) else { return false }
        return await runEdit(target.project, selecting: target.selection, transition: .undo, label: "undo")
    }

    /// Re-applies the most recently undone edit (its AFTER state) as a new save; the entry moves back
    /// to the Undo stack only when the save is `completed`.
    @discardableResult
    func redo() async -> Bool {
        guard canRedo, let entry = redoStack.last else { return false }
        guard let target = restoredState(entry.after, failure: .redoFailed) else { return false }
        return await runEdit(target.project, selecting: target.selection, transition: .redo, label: "redo")
    }

    /// Builds a captured state onto the CURRENT Project (same identity, orientation, createdAt; fresh
    /// `updatedAt`). A captured selection that is no longer active falls back to the first active Clip.
    ///
    /// History never forgets durable media: a Clip the current Project owns but the target state
    /// does not know (it was added by an edit that is now being undone) is kept as a pending-
    /// deleted, inactive Clip with its position recorded (ADR-037 / ADR-038) — recoverable by Redo,
    /// visible to the future cleanup slice, never an orphaned file, never physically removed here.
    private func restoredState(_ state: EditorEditState, failure: ProjectEditorMessage) -> (project: VlogProject, selection: UUID?)? {
        let restored: VlogProject
        do {
            let known = Set(state.clips.map(\.id) + state.deletedClips.map(\.id))
            let unknown = project.durableClips.filter { !known.contains($0.id) }.map(\.id)
            var retained: [VlogClip] = []
            if !unknown.isEmpty {
                var working = project
                for id in unknown where working.clips.contains(where: { $0.id == id }) { try working.deleteClip(id: id) }
                retained = working.deletedClips.filter { unknown.contains($0.id) }
            }
            restored = try VlogProject(
                id: project.id, createdAt: project.createdAt, updatedAt: .now, orientation: project.orientation,
                clips: state.clips, deletedClips: state.deletedClips + retained, music: state.music
            )
        } catch {
            editorMessage = failure
            return nil
        }
        let selection = state.selectedClipID.flatMap { id in restored.clips.contains { $0.id == id } ? id : nil } ?? restored.clips.first?.id
        return (project: restored, selection: selection)
    }

    // MARK: - Gated commit (ADR-050 050-D D8.0 / D8.5a P1 · P2 · P4 · P7)

    /// How a `completed` save changes the session history — applied exactly once, together with the state.
    private enum HistoryTransition {
        /// A new edit: push one entry, abandon the Redo branch.
        case push(EditorHistoryEntry.Kind)
        /// Move the newest Undo entry to the Redo stack.
        case undo
        /// Move the newest Redo entry back to the Undo stack.
        case redo
    }

    private enum CommitResult: Equatable {
        case completed, notSaved, locked
        /// Locked before any save attempt (no valid expectation): files this operation created are still its own.
        case lockedBeforeSave
    }

    /// Gate-acquiring entry for Reorder / Delete / Undo / Redo. The in-flight flag is set before the gate
    /// is awaited (blocking every other mutation, drag and navigation) and cleared once the outcome is
    /// applied. Returns true only for a `completed` save.
    private func runEdit(_ updated: VlogProject, selecting selection: UUID?, transition: HistoryTransition, label: StaticString) async -> Bool {
        guard !isCoreMutationBlocked else { return false }
        isCommittingMutation = true
        return await runReservedEdit(updated, selecting: selection, transition: transition, label: label)
    }

    /// The edit after its in-flight flag was reserved (synchronously, by the caller).
    private func runReservedEdit(_ updated: VlogProject, selecting selection: UUID?, transition: HistoryTransition, label: StaticString) async -> Bool {
        defer { isCommittingMutation = false; pendingDropOrder = nil }
        let base = project, baseSelection = selectedClipID
        #if DEBUG
        // UI-test seam: lets another holder take the shared gate first, so the edit visibly waits for it.
        await debugBeforeEditGate?()
        #endif
        return await lifecycle.withExclusiveAccess {
            // A held drop order ends in the same synchronous step that applies the outcome (no suspension
            // point in between): adopted with `completed`, replaced by the last confirmed order otherwise.
            defer { pendingDropOrder = nil }
            guard let prior = verifiedPriorInsideGate(base: base, label: label) else { return false }
            return commitInsideGate(updated, prior: prior, base: base, baseSelection: baseSelection, selecting: selection,
                                    transition: transition, notSaved: .changesNotSaved, label: label) == .completed
        }
    }

    /// INSIDE the gate: the fresh prior read (OD-10) must equal the Editor's base exactly (full state,
    /// timestamps included). Otherwise the Editor is locked before any save or materialisation — stale or
    /// unreadable → `recheckRequired` (never claiming the store is unchanged), absent → `projectMissing`.
    private func verifiedPriorInsideGate(base: VlogProject, label: StaticString) -> VlogProject? {
        let short = String(base.id.uuidString.prefix(8))
        switch repository.observePersistedProject(id: base.id) {
        case .present(let stored) where ProjectStateSnapshot(stored) == ProjectStateSnapshot(base):
            return stored
        case .present:
            MellowLog.app.error("Project editor \(label, privacy: .public) stopped project=\(short, privacy: .public) reason=stale")
            reconciliation = .recheckRequired
        case .unreadable:
            MellowLog.app.error("Project editor \(label, privacy: .public) stopped project=\(short, privacy: .public) reason=priorUnreadable")
            reconciliation = .recheckRequired
        case .absent:
            MellowLog.app.error("Project editor \(label, privacy: .public) stopped project=\(short, privacy: .public) reason=projectAbsent")
            reconciliation = .projectMissing
        }
        return nil
    }

    /// The ONE inner commit every Editor mutation uses. Assumes the lifecycle gate is held and never
    /// acquires it. Builds the update expectation from the verified prior, saves once, observes (OD-10)
    /// and classifies (D8.0) with no suspension point, then applies the outcome:
    /// `completed` (also after a thrown save, P4) → the intended state and its history transition are
    /// published together; `priorConfirmed` → state and history unchanged, acknowledgement-only copy;
    /// `committedUnverified` / `indeterminate` → the Editor locks for reconciliation (P2), media preserved.
    private func commitInsideGate(_ updated: VlogProject, prior: VlogProject, base: VlogProject, baseSelection: UUID?, selecting selection: UUID?, transition: HistoryTransition, notSaved: ProjectEditorMessage, label: StaticString) -> CommitResult {
        assert(lifecycle.isHeld, "the Editor commit runs inside the shared lifecycle gate")
        let short = String(updated.id.uuidString.prefix(8))
        let expectation: ProjectSaveExpectation
        do { expectation = try ProjectSaveExpectation.update(from: prior, to: updated) } catch {
            reconciliation = .recheckRequired
            return .lockedBeforeSave
        }
        guard expectation.isStructurallyValid, !expectation.isIndistinguishable else {
            reconciliation = .recheckRequired
            return .lockedBeforeSave
        }
        var saveError: Error?
        do { try repository.update(updated) } catch { saveError = error }
        let observation = repository.observePersistedState(for: expectation)
        switch ProjectSaveOutcomeClassifier.classify(saveError == nil ? .succeeded : .threw, expectation: expectation, observation: observation) {
        case .completed:
            if let saveError {
                MellowLog.app.error("Project editor \(label, privacy: .public) completed despite save error project=\(short, privacy: .public): \(String(describing: saveError), privacy: .public)")
            }
            // State and history change together, synchronously: no observer sees one without the other.
            let after = EditorEditState(project: updated, selectedClipID: selection)
            project = updated
            selectedClipID = selection
            invalidateChangedThumbnails()
            switch transition {
            case .push(let kind):
                undoStack.append(EditorHistoryEntry(kind: kind, before: EditorEditState(project: base, selectedClipID: baseSelection), after: after))
                redoStack.removeAll()
            case .undo:
                redoStack.append(undoStack.removeLast())
            case .redo:
                undoStack.append(redoStack.removeLast())
            }
            #if DEBUG
            MellowLog.app.info("Project editor \(label, privacy: .public) saved \(updated.id.uuidString, privacy: .public) active=\(updated.clips.count, privacy: .public) pendingDeleted=\(updated.deletedClips.count, privacy: .public)")
            #endif
            return .completed
        case .priorConfirmed:
            MellowLog.app.error("Project editor \(label, privacy: .public) not saved project=\(short, privacy: .public): \(String(describing: saveError), privacy: .public)")
            editorMessage = notSaved
            return .notSaved
        case .committedUnverified(let reason):
            MellowLog.app.error("Project editor \(label, privacy: .public) save unverified project=\(short, privacy: .public) reason=\(String(describing: reason), privacy: .public)")
            reconciliation = .saveUnverified
            return .locked
        case .indeterminate(let reason):
            MellowLog.app.error("Project editor \(label, privacy: .public) save indeterminate project=\(short, privacy: .public) reason=\(String(describing: reason), privacy: .public)")
            reconciliation = .saveIndeterminate
            return .locked
        }
    }

    // MARK: - Availability (STEP 13, ADR-040)

    /// Derived availability of a Clip. Unknown (not yet evaluated, or no checker) = available.
    func availability(for clipID: UUID) -> ClipAvailability {
        availabilityByClipID[clipID] ?? .available
    }

    /// Evaluates availability for every ACTIVE Clip through the checker (one existence resolution per
    /// Clip, off the Main Actor, no decode, no thumbnails) and publishes each answer only if it is
    /// still current: same evaluation generation, Clip still active with the same media reference.
    /// Runs on Editor load and after every active-set change (the view's thumbnail load task), so
    /// Add / Delete / Undo / Redo / Replace re-derive it; there is no timer and no polling.
    func refreshAvailability() async {
        guard let checker = availabilityChecker else { return }
        availabilityGeneration += 1
        let generation = availabilityGeneration
        let clips = project.clips
        await withTaskGroup(of: (VlogClip, ClipAvailability).self) { group in
            for clip in clips {
                group.addTask { (clip, await checker.availability(for: clip)) }
            }
            for await (clip, availability) in group {
                applyAvailability(availability, for: clip, generation: generation)
            }
        }
    }

    private func applyAvailability(_ availability: ClipAvailability, for clip: VlogClip, generation: Int) {
        guard generation == availabilityGeneration,
              project.clips.first(where: { $0.id == clip.id })?.mediaRelativePath == clip.mediaRelativePath else { return }
        availabilityByClipID[clip.id] = availability
    }

    // MARK: - Thumbnails

    /// Presentation for a cell: structural unavailability wins over every thumbnail state (a late
    /// image can never make a known-missing Clip look ready), otherwise the thumbnail result.
    func thumbnail(for clipID: UUID) -> ClipThumbnailPresentation {
        if availability(for: clipID).isUnavailable { return .mediaUnavailable }
        return thumbnailStates[clipID] ?? .loading
    }

    /// The request identity a result must still match to be published for `clipID`. Nil when no
    /// load is active or the clip is not (any longer) part of this Project.
    func currentThumbnailRequest(for clipID: UUID) -> ClipThumbnailRequest? {
        guard let scale = activeThumbnailScale, let clip = project.clips.first(where: { $0.id == clipID }) else { return nil }
        return ClipThumbnailRequest(
            clip: clip,
            orientation: project.orientation,
            maximumPixelSize: ClipThumbnailPixelSize(points: Self.thumbnailPointSize, scale: scale)
        )
    }

    /// Re-derives availability first, then requests every not-yet-ready thumbnail of every AVAILABLE
    /// Clip in logical order and publishes each result as it arrives. A structurally unavailable Clip
    /// is never requested (no retry storm; its cell shows the unavailable presentation). Runs until
    /// all requests settle or the caller is cancelled (the view's `.task`), so no generation work
    /// outlives the screen. Generation itself happens inside the service, off the Main Actor.
    func loadThumbnails(displayScale: CGFloat) async {
        await refreshAvailability()
        guard !Task.isCancelled else { return }
        activeThumbnailScale = displayScale
        let requests = orderedClips.compactMap { clip -> ClipThumbnailRequest? in
            switch thumbnail(for: clip.id) {
            case .ready, .mediaUnavailable: return nil
            case .loading, .unavailable: return currentThumbnailRequest(for: clip.id)
            }
        }
        let thumbnails = self.thumbnails
        await withTaskGroup(of: Void.self) { group in
            for request in requests {
                group.addTask {
                    let outcome: Result<CGImage, Error>
                    do { outcome = .success(try await thumbnails.thumbnail(for: request)) } catch { outcome = .failure(error) }
                    await self.applyThumbnailResult(outcome, for: request)
                }
            }
        }
        if Task.isCancelled { stopThumbnailLoading() }
    }

    /// A Clip whose media reference or trim range changed (Trim, Undo / Redo of one, Replace) no longer shows its old
    /// thumbnail: its state returns to loading and the next load (`thumbnailLoadIdentity` changed) asks again.
    private func invalidateChangedThumbnails() {
        for clip in project.clips {
            guard let source = thumbnailSources[clip.id], source != ClipThumbnailSource(clip) else { continue }
            thumbnailSources[clip.id] = nil
            thumbnailStates[clip.id] = nil
        }
    }

    /// What the thumbnail load depends on: the active Clips' media and trim ranges, order-independent (a reorder or
    /// a selection change does not re-run it).
    var thumbnailLoadIdentity: Set<ClipThumbnailSource> { Set(project.clips.map(ClipThumbnailSource.init)) }

    /// Ends the active load: any result that arrives afterwards is stale and dropped.
    func stopThumbnailLoading() {
        activeThumbnailScale = nil
    }

    /// Identity-aware publication (ARCHITECTURE §56 / ADR-021 late-result rule). A result is applied
    /// only if the request it answers is still exactly the current request for that Clip in this
    /// Project — same Project, same Clip identity, same media reference, trim range and pixel budget.
    /// Late or foreign results are discarded; they never overwrite another Clip's state.
    func applyThumbnailResult(_ result: Result<CGImage, Error>, for request: ClipThumbnailRequest) {
        guard request.projectID == project.id, currentThumbnailRequest(for: request.clipID) == request,
              !availability(for: request.clipID).isUnavailable else { return }
        switch result {
        case .success(let image):
            thumbnailStates[request.clipID] = .ready(image)
            thumbnailSources[request.clipID] = ClipThumbnailSource(request)
        case .failure(let error):
            // A cancelled request is not a failed thumbnail; the next load simply asks again.
            if let error = error as? ClipThumbnailError, error == .cancelled { return }
            if error is CancellationError { return }
            thumbnailStates[request.clipID] = .unavailable
        }
    }
}

/// Compact, locale-independent duration label for the editor shell (e.g. "2.0s").
enum ClipDurationText {
    static func string(_ time: MediaTime) -> String {
        let seconds = time.timescale > 0 ? Double(time.value) / Double(time.timescale) : 0
        return L("%.1fs", seconds)
    }

    static func string(seconds: Double) -> String { L("%.1fs", seconds.isFinite ? seconds : 0) }
}
