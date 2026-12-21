import CryptoKit
import Foundation

/// Why an Export cannot start for the current Project (ADR-026, ROADMAP Phase 9 Task 21): no Operation is begun and
/// no output is made.
enum ExportBlockReason: Error, Equatable, Sendable {
    /// No active Clip.
    case empty
    /// An unresolved unavailable Clip (Replace or Delete it first).
    case unavailableClips
}

/// The immutable Project state one Export renders (ADR-060 "fresh immutable snapshot"): the same composition request,
/// committed audio levels and captions the Full Vlog Preview uses, all taken from ONE committed `VlogProject` value.
/// Every Export and re-Export makes a new one; edits after it never reach a running render.
struct ExportSnapshot: Equatable, Sendable {
    let projectID: UUID
    /// The shared composition request (Clip order, effective trim, framing, orientation, music choice).
    let request: PreviewCompositionRequest
    /// Committed Clip volumes and music volume (no slider taps / glides, ADR-060).
    let levels: PreviewAudioLevels
    /// Each Clip's committed captions (C1 overlay).
    let captions: [UUID: [ClipCaption]]
    let durationSeconds: Double
    /// Identity of everything that shapes the output, to tell whether a retained result still matches the Project.
    let fingerprint: String

    /// The snapshot of `project`'s committed state, or why Export is blocked. `availability` absent for a Clip means
    /// not yet evaluated and is treated as available (same rule as preview); a file that is in fact missing then fails
    /// the strict build with a typed error rather than being left out.
    static func make(project: VlogProject, availability: [UUID: ClipAvailability]) throws(ExportBlockReason) -> ExportSnapshot {
        let clips = project.clips
        guard !clips.isEmpty else { throw .empty }
        guard !clips.contains(where: { availability[$0.id]?.isUnavailable ?? false }) else { throw .unavailableClips }
        let request = PreviewCompositionRequest(projectID: project.id, orientation: project.orientation,
                                                clips: clips.map(PreviewSourceClip.init), musicTrackID: project.music?.trackID)
        let levels = PreviewAudioLevels(clips: clips, music: project.music)
        let captions = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, $0.captions) })
        return ExportSnapshot(projectID: project.id, request: request, levels: levels, captions: captions,
                              durationSeconds: project.totalDuration.seconds, fingerprint: fingerprint(of: project))
    }

    /// SHA-256 over a canonical encoding of the output-shaping state plus the profile revision. Selection, names and
    /// timestamps do not take part.
    static func fingerprint(of project: VlogProject) -> String {
        let payload = FingerprintPayload(
            profile: profileRevision,
            projectID: project.id,
            orientation: project.orientation.rawValue,
            clips: project.clips.map {
                .init(id: $0.id, media: $0.mediaRelativePath.value, trimStart: $0.trimStart, trimDuration: $0.trimDuration,
                      framing: $0.framing, captions: $0.captions, volume: $0.audioVolume)
            },
            musicTrackID: project.music?.trackID,
            musicVolume: project.music?.volume)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = (try? encoder.encode(payload)) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Bumped when the encoding profile or render semantics change, so an older result never counts as current.
    static let profileRevision = "adr060-v1"

    private struct FingerprintPayload: Encodable {
        struct Clip: Encodable {
            let id: UUID
            let media: String
            let trimStart: MediaTime
            let trimDuration: MediaTime
            let framing: ClipFraming?
            let captions: [ClipCaption]
            let volume: Int
        }
        let profile: String
        let projectID: UUID
        let orientation: String
        let clips: [Clip]
        let musicTrackID: String?
        let musicVolume: Int?
    }
}
