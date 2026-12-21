import CoreGraphics
import CoreMedia
import Foundation

// Canonical composition description shared by preview (and later export, ADR-013): what the Project
// State says the Vlog is, independent of AVFoundation objects. Pure values, unit-testable.

/// One Clip as the composition sees it: media identity plus the effective edit state.
struct PreviewSourceClip: Hashable, Sendable {
    let clipID: UUID
    let mediaRelativePath: RelativeMediaPath
    let trimStart: MediaTime
    let trimDuration: MediaTime
    let framing: ClipFraming?

    init(clip: VlogClip) {
        clipID = clip.id
        mediaRelativePath = clip.mediaRelativePath
        trimStart = clip.trimStart
        trimDuration = clip.trimDuration
        framing = clip.framing
    }

    /// The Clip over an explicit range of its media (the Trim screen plays the whole accepted editable range while
    /// the draft is adjusted; Phase 7). Same media, framing and composition semantics as the committed Clip.
    init(clip: VlogClip, rangeStart: MediaTime, rangeDuration: MediaTime) {
        clipID = clip.id
        mediaRelativePath = clip.mediaRelativePath
        trimStart = rangeStart
        trimDuration = rangeDuration
        framing = clip.framing
    }
}

/// Everything one composition is built from. Two equal requests describe the same Vlog.
struct PreviewCompositionRequest: Hashable, Sendable {
    let projectID: UUID
    let orientation: ProjectOrientation
    /// Direct concatenation in this order (ARCHITECTURE §45).
    let clips: [PreviewSourceClip]
    /// ADR-057: the bundled background music track laid under the whole timeline, or nil. Only the choice is part of
    /// the composition; the volumes are applied as an audio mix without rebuilding it.
    var musicTrackID: String? = nil
    /// ADR-057 Revision 3: the timeline is a whole Project, so its original sound fades out at the end. False for a
    /// single Clip shown on its own (the Trim screen, the blocked-mode selected Clip), which is not the Project end.
    var fadesAtProjectEnd = true

    var mediaPaths: Set<RelativeMediaPath> { Set(clips.map(\.mediaRelativePath)) }
}

/// What the Editor may preview for the current state (ARCHITECTURE §46, ADR-026, ADR-052).
enum PreviewEligibility: Hashable, Sendable {
    /// Every active Clip is usable: the whole Project plays in Clip order.
    case fullProject
    /// An unresolved unavailable Clip blocks the Full Vlog Preview; only the selected healthy Clip plays.
    case selectedClipOnly(UUID)
    /// Full preview is blocked and the selection is itself unavailable (or there is none): nothing plays.
    case blocked
    /// No active Clip: nothing to preview.
    case empty

    /// True when an unresolved unavailable Clip blocks the Full Vlog Preview.
    var isFullPreviewBlocked: Bool {
        switch self {
        case .selectedClipOnly, .blocked: return true
        case .fullProject, .empty: return false
        }
    }
}

/// The eligibility of the current state and, when something can play, the composition request for it.
struct PreviewPlan: Hashable, Sendable {
    let eligibility: PreviewEligibility
    let request: PreviewCompositionRequest?

    /// `clips` is the committed logical order of the active Clips. `availability` absent for a Clip means not
    /// yet evaluated and is treated as available (same rule as the Editor, ADR-040); a file that turns out
    /// to be missing fails the build instead, and the next availability pass blocks it properly.
    /// `music` plays under the Full Vlog Preview only (a single blocked-mode Clip plays its own sound).
    static func make(projectID: UUID, orientation: ProjectOrientation, clips: [VlogClip],
                     availability: [UUID: ClipAvailability], selectedClipID: UUID?, musicTrackID: String? = nil) -> PreviewPlan {
        guard !clips.isEmpty else { return PreviewPlan(eligibility: .empty, request: nil) }
        let isUnavailable: (VlogClip) -> Bool = { availability[$0.id]?.isUnavailable ?? false }
        guard clips.contains(where: isUnavailable) else {
            let request = PreviewCompositionRequest(projectID: projectID, orientation: orientation, clips: clips.map(PreviewSourceClip.init),
                                                    musicTrackID: musicTrackID)
            return PreviewPlan(eligibility: .fullProject, request: request)
        }
        guard let selectedClipID, let selected = clips.first(where: { $0.id == selectedClipID }), !isUnavailable(selected) else {
            return PreviewPlan(eligibility: .blocked, request: nil)
        }
        let request = PreviewCompositionRequest(projectID: projectID, orientation: orientation, clips: [PreviewSourceClip(clip: selected)],
                                                fadesAtProjectEnd: false)
        return PreviewPlan(eligibility: .selectedClipOnly(selected.id), request: request)
    }
}

/// Where each Clip sits on the composition timeline (direct concatenation, no gaps, no overlaps).
struct PreviewTimeline: Equatable, Sendable {
    struct Segment: Equatable, Sendable {
        let clipID: UUID
        let start: CMTime
        let duration: CMTime
        var end: CMTime { CMTimeAdd(start, duration) }
    }

    let segments: [Segment]

    init(clips: [PreviewSourceClip]) {
        var cursor = CMTime.zero
        var segments: [Segment] = []
        for clip in clips {
            let duration = clip.trimDuration.asCMTime
            segments.append(Segment(clipID: clip.clipID, start: cursor, duration: duration))
            cursor = CMTimeAdd(cursor, duration)
        }
        self.segments = segments
    }

    var duration: CMTime { segments.last?.end ?? .zero }

    func start(of clipID: UUID) -> CMTime? {
        segments.first { $0.clipID == clipID }?.start
    }

    /// The Clip playing at `time`: a boundary belongs to the Clip that starts there; the end (and anything
    /// beyond it) belongs to the last Clip, anything before zero to the first.
    func clipID(at time: CMTime) -> UUID? {
        guard let last = segments.last else { return nil }
        for segment in segments where CMTimeCompare(time, segment.end) < 0 {
            return segment.clipID
        }
        return last.clipID
    }
}

/// Fill + Crop placement of one Clip's presentation frame on the Project canvas (ARCHITECTURE §43–44).
enum PreviewCanvasGeometry {
    /// 1080p canvas in the Project orientation (ADR-013).
    static func canvasSize(for orientation: ProjectOrientation) -> CGSize {
        switch orientation {
        case .portrait9x16: return CGSize(width: 1080, height: 1920)
        case .landscape16x9: return CGSize(width: 1920, height: 1080)
        }
    }

    /// Transform from the track's natural pixel space to the canvas: the preferred (display) transform
    /// normalised to start at the origin, then an aspect-fill scale and a translation that keeps the frame
    /// covering the canvas.
    ///
    /// No framing = centred fill. Phase 7 owns the framing UX; until then a stored framing is applied as
    /// "normalised centre of the presentation frame + scale relative to aspect fill (>= 1)", clamped so no
    /// empty canvas area is ever shown.
    static func transform(naturalSize: CGSize, preferredTransform: CGAffineTransform,
                          canvas: CGSize, framing: ClipFraming?) -> CGAffineTransform {
        let presented = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let display = preferredTransform.concatenating(CGAffineTransform(translationX: -presented.minX, y: -presented.minY))
        let width = abs(presented.width), height = abs(presented.height)
        guard width > 0, height > 0, canvas.width > 0, canvas.height > 0 else { return display }
        let fill = max(canvas.width / width, canvas.height / height)
        let userScale = framing.map { $0.scale.isFinite ? max(1, $0.scale) : 1 } ?? 1
        let scale = fill * userScale
        let scaled = CGSize(width: width * scale, height: height * scale)
        let centerX = framing.map { clampUnit($0.normalizedCenterX) } ?? 0.5
        let centerY = framing.map { clampUnit($0.normalizedCenterY) } ?? 0.5
        let tx = min(0, max(canvas.width - scaled.width, canvas.width / 2 - centerX * scaled.width))
        let ty = min(0, max(canvas.height - scaled.height, canvas.height / 2 - centerY * scaled.height))
        return display
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: tx, y: ty))
    }

    private static func clampUnit(_ value: Double) -> CGFloat {
        value.isFinite ? CGFloat(min(1, max(0, value))) : 0.5
    }
}

extension MediaTime {
    var asCMTime: CMTime { CMTime(value: value, timescale: timescale) }
}
