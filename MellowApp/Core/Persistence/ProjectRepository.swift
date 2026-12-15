import Foundation

@MainActor
protocol ProjectRepository {
    func create(_ project: VlogProject) throws
    func project(id: UUID) throws -> VlogProject?
    func recentProjects() throws -> [VlogProject]
    /// Whole-Project autosave. Reconciles every durable Clip (active + pending-deleted) by identity
    /// and NEVER removes Clip metadata: a persisted Clip missing from the incoming Project is a
    /// caller bug and is rejected (`missingDurableClip`), not silently deleted (ADR-021).
    func update(_ project: VlogProject) throws
    /// Explicit physical-cleanup boundary for one pending-deleted Clip's metadata. Refused for an
    /// active Clip (`clipNotPendingDeletion`, also thrown for an already-finalized row). Media files
    /// are not touched here; `ProjectMediaCleanupCoordinator` sequences file removal → verified
    /// absence → this call (ADR-039). Maintenance semantics: must NOT bump the Project's `updatedAt`.
    func finalizeDeletedClip(projectID: UUID, clipID: UUID) throws
    func deleteProject(id: UUID) throws
    /// The Projects eligible to be the V1 saved Project, most recent first (ADR-033 Clarification 2026-11-24):
    /// `recentProjects()` minus every Project retired by an explicit deletion of the then-current Project. Retired
    /// Projects keep their rows, Clips and media and stay in `recentProjects()`. Throws when the rows or the
    /// eligibility record cannot be read — never a guess.
    func loadableProjects() throws -> [VlogProject]
    /// Explicit deletion of the current saved Project (ADR-036 Revision 1): deletes `id` and, with the same
    /// commit boundary, retires every other Project that exists at that moment from loading. If the deletion does
    /// not commit, nothing is retired and `id` stays loadable.
    func deleteCurrentProject(id: UUID) throws
    /// Saved-Project replacement (ADR-033 Revision 1 / ADR-050 OD-14): inserts `project` (B) and deletes
    /// the Project `previousID` (A) with all of A's durable Clip rows, active and pending-deleted, in ONE
    /// explicit save. Everything that can fail is validated before anything is staged: A must exist
    /// (`projectNotFound`), B's ID must be absent (`duplicateProject`), and no B Clip identity may already
    /// exist in the store (`clipIdentityConflict`). Media files are never touched here; callers keep A's
    /// media until B's complete saved state and A's absence are confirmed. A thrown error does not prove
    /// the prior durable state, and one save call is not a crash / power-loss atomicity guarantee.
    func replaceProject(previousID: UUID, with project: VlogProject) throws
    /// One Project's persisted state under the accepted OD-10 observation policy (ADR-050 050-D): a read
    /// failure is `.unreadable`, never absence. Used for the in-gate prior snapshot (D8.5a P1).
    func observePersistedProject(id: UUID) -> ObservedProjectRecord
    /// The persisted state a save expectation needs, under the same OD-10 policy, for
    /// `ProjectSaveOutcomeClassifier`. Several fetches, not one atomic snapshot: callers serialize it with
    /// lifecycle mutations (the lifecycle gate).
    func observePersistedState(for expectation: ProjectSaveExpectation) -> PersistedStateObservation
    /// The current saved Project's ID under the same OD-10 policy, with the existing current-Project ordering
    /// (`recentProjects()` order: every row decoded, `RecentProjectOrdering`). Any fetch or conversion failure
    /// is `.unreadable` — never "no Project". Not a cache-independence or atomic-snapshot guarantee; callers
    /// serialize it with lifecycle mutations.
    func observeCurrentProjectID() -> ObservedCurrentProject
}

/// Result of a fresh-read lookup of the current saved Project.
enum ObservedCurrentProject: Equatable, Sendable {
    /// The read succeeded and found no Project.
    case none
    case project(UUID)
    case unreadable
}

enum ProjectRepositoryError: Error, Equatable {
    case duplicateProject
    case projectNotFound
    case projectOrientationImmutable
    case invalidPersistedMetadata
    /// `update` was handed a Project that omits a Clip the store still holds.
    case missingDurableClip
    case clipNotPendingDeletion
    /// `replaceProject` was handed a Clip identity that already exists in the store (any Project).
    case clipIdentityConflict
    /// `replaceProject`'s staged rows did not map back to the exact incoming Project.
    case replacementMappingMismatch
}

extension ProjectRepository {
    /// Default for repositories with no notion of retired Projects (simple test doubles): everything is loadable.
    func loadableProjects() throws -> [VlogProject] { try recentProjects() }
    func deleteCurrentProject(id: UUID) throws { try deleteProject(id: id) }
}

/// Which Projects an explicit deletion retired from loading (ADR-033 Clarification 2026-11-24). Not part of the
/// SwiftData schema: it is a small record scoped to one store.
///
/// `pending` is written BEFORE the current Project's row is deleted and is in force only once that row is absent —
/// so a deletion that never commits retires nothing, while a deletion that commits retires the others even if the
/// process ends before the record is tidied. `retired` is the settled set.
struct ProjectLoadEligibility: Codable, Equatable {
    struct Pending: Codable, Equatable {
        var deleted: UUID
        var retire: Set<UUID>
    }
    var retired: Set<UUID> = []
    var pending: Pending?

    /// The Projects excluded from loading, given the IDs of the rows that exist right now.
    func excluded(existing: Set<UUID>) -> Set<UUID> {
        guard let pending, !existing.contains(pending.deleted) else { return retired }
        return retired.union(pending.retire)
    }

    /// The record as it should be stored given the existing rows: a pending deletion that committed is folded
    /// into `retired`, one that did not is dropped, and IDs whose rows are gone are forgotten.
    func settled(existing: Set<UUID>) -> ProjectLoadEligibility {
        ProjectLoadEligibility(retired: excluded(existing: existing).intersection(existing), pending: nil)
    }
}
