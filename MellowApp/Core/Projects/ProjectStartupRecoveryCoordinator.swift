import Foundation
import OSLog

/// Outcome counters of startup orphan recovery (STEP 12B). Tests / DEBUG diagnostics only.
struct ProjectStartupRecoveryReport: Equatable, Sendable {
    var workspacesRemoved = 0
    var workspaceFailures = 0
    var orphanProjectDirsRemoved = 0
    var orphanProjectDirFailures = 0
    var orphanMediaRemoved = 0
    var orphanMediaFailures = 0
    /// Canonical media files kept because a durable Clip (active or pending) still references them.
    var preservedReferenced = 0
    /// Entries kept because their shape / type / link status is not one Mellow owns.
    var noncanonicalPreserved = 0
    /// Projects whose scan was skipped because an Editor session was live for them.
    var skippedLiveProjects = 0
    /// Canonical Project directories left entirely untouched (no directory OR media removal) because the store
    /// read succeeded with zero Project rows (OD-12 minimum empty-store protection).
    var skippedByEmptyStoreGuard = 0
    /// Canonical Project directories left untouched because the Project rows could not be read (unknown).
    var skippedRowsUnreadable = 0
    /// Abandoned Mellow-owned transfer files removed from `tmp/ProjectMediaTransfer` (050-E).
    var transferFilesRemoved = 0
    var transferFileFailures = 0
    /// Transfer-directory entries kept: not a shape Mellow writes, or created by this process (possibly live).
    var transferEntriesPreserved = 0
    /// Directories of explicitly deleted Projects (deletion marker + confirmed absent row) removed (ADR-036 R1).
    var deletedProjectDirsRemoved = 0
    var deletedProjectDirFailures = 0
    /// Markers dropped because the Project row still exists (the deletion never committed).
    var deletionMarkersDiscarded = 0
    /// Markers left alone because the row could not be read (unknown).
    var deletionMarkersUnverified = 0

    static func + (lhs: Self, rhs: Self) -> Self {
        var sum = lhs
        sum.workspacesRemoved += rhs.workspacesRemoved
        sum.workspaceFailures += rhs.workspaceFailures
        sum.orphanProjectDirsRemoved += rhs.orphanProjectDirsRemoved
        sum.orphanProjectDirFailures += rhs.orphanProjectDirFailures
        sum.orphanMediaRemoved += rhs.orphanMediaRemoved
        sum.orphanMediaFailures += rhs.orphanMediaFailures
        sum.preservedReferenced += rhs.preservedReferenced
        sum.noncanonicalPreserved += rhs.noncanonicalPreserved
        sum.skippedLiveProjects += rhs.skippedLiveProjects
        sum.skippedByEmptyStoreGuard += rhs.skippedByEmptyStoreGuard
        sum.skippedRowsUnreadable += rhs.skippedRowsUnreadable
        sum.transferFilesRemoved += rhs.transferFilesRemoved
        sum.transferFileFailures += rhs.transferFileFailures
        sum.transferEntriesPreserved += rhs.transferEntriesPreserved
        sum.deletedProjectDirsRemoved += rhs.deletedProjectDirsRemoved
        sum.deletedProjectDirFailures += rhs.deletedProjectDirFailures
        sum.deletionMarkersDiscarded += rhs.deletionMarkersDiscarded
        sum.deletionMarkersUnverified += rhs.deletionMarkersUnverified
        return sum
    }
}

/// Startup-only filesystem recovery of what a dead process left behind (ADR-039 STEP 12B):
///
///   1. abandoned canonical `ProjectWorkspace/<op>/` directories (not live in this process),
///   2. canonical `Projects/<P>/` directories whose Project row no longer exists,
///   3. canonical `Projects/<P>/Media/<C>.mov` files no durable Clip of P references.
///
/// It runs only from app-startup maintenance, after STEP 12A has reconciled known pending Clips,
/// and only inside the shared lifecycle gate. It writes no metadata, never touches a Project with a
/// live Editor session, never follows symlinks, and preserves every object it cannot prove Mellow
/// owns — an unknown file, a future subdirectory, a differently spelled name. `CaptureStaging`,
/// `tmp`, Photos and the rest of the container are outside its enumeration by construction — with one approved
/// exception (ADR-050 050-E, 2026-11-23): the direct children of `tmp/ProjectMediaTransfer`, through
/// `ProjectMediaTransferSweeper`.
@MainActor
final class ProjectStartupRecoveryCoordinator {
    private let repository: any ProjectRepository
    private let store: any ProjectOrphanRecoveryStoring
    private let lifecycle: ProjectLifecycleOperationGate
    private let isEditorSessionLive: @MainActor (UUID) -> Bool
    private let transferSweeper: ProjectMediaTransferSweeper?
    #if DEBUG
    /// UI-test seam (`-uiTestRecoveryDelay=<ms>`): awaited inside the first orphan-recovery gate
    /// section, so tests can prove an Editor load waits while the Camera does not. Never Release.
    var debugHold: (@MainActor () async -> Void)?
    #endif

    init(
        repository: any ProjectRepository,
        store: any ProjectOrphanRecoveryStoring,
        lifecycle: ProjectLifecycleOperationGate,
        isEditorSessionLive: @escaping @MainActor (UUID) -> Bool,
        transferSweeper: ProjectMediaTransferSweeper? = nil
    ) {
        self.transferSweeper = transferSweeper
        self.repository = repository
        self.store = store
        self.lifecycle = lifecycle
        self.isEditorSessionLive = isEditorSessionLive
    }

    // MARK: - Transfer files (050-E)

    /// Removes the transfer files a previous process abandoned. It does not take the lifecycle gate: picker transfers
    /// run outside it, and the sweeper excludes this process's own files through the transfer registry instead.
    func sweepAbandonedTransferFiles() async -> ProjectStartupRecoveryReport {
        var report = ProjectStartupRecoveryReport()
        guard let transferSweeper else { return report }
        let result = await transferSweeper.sweep()
        report.transferFilesRemoved = result.removed
        report.transferFileFailures = result.failures
        report.transferEntriesPreserved = result.preserved
        if result.removed + result.failures + result.preserved > 0 {
            MellowLog.app.info("Recovery transfer files removed=\(result.removed, privacy: .public) failures=\(result.failures, privacy: .public) preserved=\(result.preserved, privacy: .public)")
        }
        return report
    }

    // MARK: - Workspaces

    /// Removes every canonical workspace directory not owned by a live operation of this process.
    /// No age threshold: a workspace can only be live through the store's own registry.
    func sweepAbandonedWorkspaces() async -> ProjectStartupRecoveryReport {
        await lifecycle.withExclusiveAccess { await sweepWorkspacesExclusively() }
    }

    private func sweepWorkspacesExclusively() async -> ProjectStartupRecoveryReport {
        var report = ProjectStartupRecoveryReport()
        let entries: [ProjectRecoveryEntry]
        do {
            entries = try await store.enumerateWorkspaces()
        } catch {
            log(error: error, "Recovery workspace enumeration failed")
            return report
        }
        let candidates = entries.compactMap { entry -> UUID? in
            if case .canonical(let id) = entry { return id }
            return nil
        }
        MellowLog.app.info("Recovery workspace candidates=\(candidates.count, privacy: .public) noncanonical=\(entries.count - candidates.count, privacy: .public)")
        for entry in entries {
            switch entry {
            case .canonical(let id):
                do {
                    if try await store.removeAbandonedWorkspace(id: id) {
                        report.workspacesRemoved += 1
                        MellowLog.app.info("Recovery workspace removed op=\(Self.short(id), privacy: .public)")
                    } else {
                        report.noncanonicalPreserved += 1
                        MellowLog.app.info("Recovery workspace live op=\(Self.short(id), privacy: .public)")
                    }
                } catch {
                    report.workspaceFailures += 1
                    log(error: error, "Recovery workspace removal failed op=\(Self.short(id))")
                }
            case .noncanonical(_, let reason):
                report.noncanonicalPreserved += 1
                MellowLog.app.info("Recovery noncanonical preserved kind=workspace reason=\(reason, privacy: .public)")
            }
        }
        return report
    }

    // MARK: - Explicitly deleted Projects (ADR-036 Revision 1)

    /// Finishes the media removal of Projects the user explicitly deleted. Scoped to the marked IDs only: a marked
    /// Project's directory is removed when — and only when — a fresh read confirms its row is absent, which works
    /// with zero Project rows too. A row that still exists means the deletion never committed (the marker is
    /// dropped, nothing is removed); an unreadable row is unknown (nothing happens). Directories without a marker
    /// stay under `recoverOrphans` and its OD-12 empty-store guard, unchanged.
    func recoverExplicitlyDeletedProjects() async -> ProjectStartupRecoveryReport {
        var report = ProjectStartupRecoveryReport()
        for projectID in await store.pendingProjectDeletions() {
            let outcome: ProjectStartupRecoveryReport = await lifecycle.withExclusiveAccess {
                var part = ProjectStartupRecoveryReport()
                guard !isEditorSessionLive(projectID) else { part.skippedLiveProjects = 1; return part }
                switch repository.observePersistedProject(id: projectID) {
                case .present:
                    await store.clearPendingProjectDeletion(projectID: projectID)
                    part.deletionMarkersDiscarded = 1
                case .unreadable:
                    part.deletionMarkersUnverified = 1
                case .absent:
                    do {
                        try await store.removeOrphanProjectDirectory(projectID: projectID)
                        await store.clearPendingProjectDeletion(projectID: projectID)
                        part.deletedProjectDirsRemoved = 1
                        MellowLog.app.info("Recovery deleted project directory removed project=\(Self.short(projectID), privacy: .public)")
                    } catch {
                        part.deletedProjectDirFailures = 1
                        log(error: error, "Recovery deleted project directory removal failed project=\(Self.short(projectID))")
                    }
                }
                return part
            }
            report = report + outcome
        }
        return report
    }

    // MARK: - Orphan Project directories and media

    /// Absent-Project directories first (whole directory), then the narrow media scan of each
    /// existing Project. Each Project is its own gate section so a queued Editor load / composition
    /// is never held behind unrelated work.
    ///
    /// OD-12 minimum empty-store protection (owner decision 2026-10-06): the first gate section reads the persisted
    /// Project rows together with the canonical Project directories. Zero rows read successfully with at least one
    /// canonical Project directory → this pass skips BOTH orphan-directory removal and unreferenced-media removal for
    /// every Project directory. Rows that cannot be read → unknown, skipped the same way (never inferred absent).
    /// The guard establishes no store identity, recovers no metadata and does not protect against partial store
    /// loss; the abandoned-workspace sweep is separate and unchanged.
    func recoverOrphans() async -> ProjectStartupRecoveryReport {
        var report = ProjectStartupRecoveryReport()
        let entries: [ProjectRecoveryEntry]
        let rowCount: Int?
        do {
            (entries, rowCount) = try await lifecycle.withExclusiveAccess {
                #if DEBUG
                if let debugHold { await debugHold() }
                #endif
                let directories = try await store.enumerateProjectDirectories()
                do { return (directories, try repository.recentProjects().count) } catch {
                    log(error: error, "Recovery project rows unreadable")   // unknown, never absence
                    return (directories, nil)
                }
            }
        } catch {
            log(error: error, "Recovery project enumeration failed")
            return report
        }
        let canonicalCount = entries.filter { if case .canonical = $0 { return true } else { return false } }.count
        let skipAllProjects: Bool
        if rowCount == nil, canonicalCount > 0 {
            skipAllProjects = true
            report.skippedRowsUnreadable = canonicalCount
            MellowLog.app.error("Recovery project rows unreadable; project directories and media left untouched count=\(canonicalCount, privacy: .public)")
        } else if rowCount == 0, canonicalCount > 0 {
            skipAllProjects = true
            report.skippedByEmptyStoreGuard = canonicalCount
            MellowLog.app.error("Recovery empty-store guard: zero Project rows with project directories; directories and media left untouched count=\(canonicalCount, privacy: .public)")
        } else {
            skipAllProjects = false
        }
        MellowLog.app.info("Recovery started projectDirectories=\(entries.count, privacy: .public)")
        for entry in entries {
            switch entry {
            case .canonical where skipAllProjects:
                continue
            case .canonical(let projectID):
                report = report + (await lifecycle.withExclusiveAccess { await recoverProjectExclusively(projectID) })
            case .noncanonical(_, let reason):
                report.noncanonicalPreserved += 1
                MellowLog.app.info("Recovery noncanonical preserved kind=projectDir reason=\(reason, privacy: .public)")
            }
        }
        MellowLog.app.info("Recovery complete dirsRemoved=\(report.orphanProjectDirsRemoved, privacy: .public) mediaRemoved=\(report.orphanMediaRemoved, privacy: .public) referenced=\(report.preservedReferenced, privacy: .public) noncanonical=\(report.noncanonicalPreserved, privacy: .public) failures=\(report.orphanProjectDirFailures + report.orphanMediaFailures, privacy: .public) skippedLive=\(report.skippedLiveProjects, privacy: .public) emptyStoreGuard=\(report.skippedByEmptyStoreGuard, privacy: .public) rowsUnreadable=\(report.skippedRowsUnreadable, privacy: .public)")
        return report
    }

    /// Inside the gate. A live Editor session owns the Project: nothing is evaluated.
    private func recoverProjectExclusively(_ projectID: UUID) async -> ProjectStartupRecoveryReport {
        var report = ProjectStartupRecoveryReport()
        let label = Self.short(projectID)
        guard !isEditorSessionLive(projectID) else {
            report.skippedLiveProjects += 1
            MellowLog.app.info("Recovery live project skipped project=\(label, privacy: .public)")
            return report
        }

        // Absent row → the whole canonical directory is an orphan (re-read immediately before removal).
        let project: VlogProject?
        do { project = try repository.project(id: projectID) } catch {
            log(error: error, "Recovery project load failed project=\(label)")
            return report
        }
        guard project != nil else {
            MellowLog.app.info("Recovery orphan project candidate project=\(label, privacy: .public)")
            do {
                try await store.removeOrphanProjectDirectory(projectID: projectID)
                report.orphanProjectDirsRemoved += 1
                MellowLog.app.info("Recovery orphan project removed project=\(label, privacy: .public)")
            } catch {
                report.orphanProjectDirFailures += 1
                log(error: error, "Recovery orphan project removal failed project=\(label)")
            }
            return report
        }

        // Existing row → only canonical `<UUID>.mov` children of Media/ that no durable Clip
        // (active OR pending) references by ID or by path. Nothing else in the directory is touched.
        let entries: [ProjectRecoveryEntry]
        do { entries = try await store.enumerateCommittedMedia(projectID: projectID) } catch {
            log(error: error, "Recovery media enumeration failed project=\(label)")
            return report
        }
        for entry in entries {
            switch entry {
            case .noncanonical(_, let reason):
                report.noncanonicalPreserved += 1
                MellowLog.app.info("Recovery noncanonical preserved kind=media project=\(label, privacy: .public) reason=\(reason, privacy: .public)")
            case .canonical(let clipID):
                guard let path = try? ProjectMediaStore.committedMediaPath(projectID: projectID, clipID: clipID) else {
                    report.noncanonicalPreserved += 1
                    continue
                }
                // Revalidate against a fresh read right before the file goes.
                guard let current = try? repository.project(id: projectID), !isEditorSessionLive(projectID) else {
                    report.preservedReferenced += 1
                    continue
                }
                if Self.isReferenced(clipID: clipID, path: path, by: current) {
                    report.preservedReferenced += 1
                    continue
                }
                MellowLog.app.info("Recovery orphan media candidate project=\(label, privacy: .public) clip=\(Self.short(clipID), privacy: .public)")
                do {
                    try await store.removeCommittedMedia(path, projectID: projectID, clipID: clipID)
                    report.orphanMediaRemoved += 1
                    MellowLog.app.info("Recovery orphan media removed clip=\(Self.short(clipID), privacy: .public)")
                } catch {
                    report.orphanMediaFailures += 1
                    log(error: error, "Recovery orphan media removal failed clip=\(Self.short(clipID))")
                }
            }
        }
        if report.preservedReferenced > 0 {
            MellowLog.app.info("Recovery referenced media preserved project=\(label, privacy: .public) count=\(report.preservedReferenced, privacy: .public)")
        }
        return report
    }

    /// The durable reference set: every active AND pending Clip, by identity and by path. Both must
    /// miss for a file to be an orphan — a Clip whose persisted path differs from canonical still
    /// proves ownership by ID, and a path match protects even a Clip with a foreign ID.
    static func isReferenced(clipID: UUID, path: RelativeMediaPath, by project: VlogProject) -> Bool {
        project.durableClips.contains { $0.id == clipID || $0.mediaRelativePath == path }
    }

    private static func short(_ id: UUID) -> String { String(id.uuidString.prefix(8)) }

    private func log(error: Error, _ message: String) {
        let details = error as NSError
        MellowLog.app.error("\(message, privacy: .public): domain=\(details.domain, privacy: .public), code=\(details.code)")
    }
}

/// ADR-050 050-E (owner decision 2026-11-23): on a later launch, reclaim the Mellow-owned files a previous process
/// left in `tmp/ProjectMediaTransfer` — a transfer copy never adopted, or a partial destination whose immediate
/// removal failed.
///
/// Removed: a direct child of the transfer directory that is a regular file (never a symlink or a directory), is
/// named exactly as `ReceivedVideoFile.receive` names its copies (`<canonical UUID>.<extension>`), and whose name
/// this process did not register (`TransferFileRegistry`). Everything else is preserved: any other name or type, any
/// file of this process (it may be in flight or awaiting adoption), and the whole directory when it is not a plain
/// directory. Nothing outside the directory is listed or touched; the directory itself is kept. A removal that fails
/// is counted and left in place — the next launch tries again; no state is persisted.
actor ProjectMediaTransferSweeper {
    struct Result: Equatable, Sendable {
        var removed = 0
        var failures = 0
        var preserved = 0
    }

    private let directory: URL
    private let registry: TransferFileRegistry
    private let fileManager = FileManager()

    init(directory: URL = ReceivedVideoFile.transferDirectory, registry: TransferFileRegistry = .shared) {
        self.directory = directory
        self.registry = registry
    }

    /// Whether `name` is exactly the shape `receive` writes: `<canonical UUID>.<alphanumeric extension>`.
    static func isTransferFileName(_ name: String) -> Bool {
        let url = URL(fileURLWithPath: name)
        let ext = url.pathExtension, stem = url.deletingPathExtension().lastPathComponent
        guard !ext.isEmpty, name == stem + "." + ext, ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return false }
        return ProjectMediaLayout.canonicalUUID(stem) != nil
    }

    func sweep() -> Result {
        var result = Result()
        // A missing directory has nothing to reclaim; anything but a plain directory (e.g. a symlink) is not ours to walk.
        guard let type = try? fileManager.attributesOfItem(atPath: directory.path)[.type] as? FileAttributeType else { return result }
        guard type == .typeDirectory, let names = try? fileManager.contentsOfDirectory(atPath: directory.path) else {
            result.preserved += 1
            return result
        }
        for name in names.sorted() {
            let url = directory.appendingPathComponent(name)
            guard Self.isTransferFileName(name), !registry.contains(name),
                  let entryType = try? fileManager.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType, entryType == .typeRegular else {
                result.preserved += 1
                continue
            }
            do {
                try fileManager.removeItem(at: url)
                result.removed += 1
            } catch {
                if fileManager.fileExists(atPath: url.path) { result.failures += 1 } else { result.removed += 1 }
            }
        }
        return result
    }
}
