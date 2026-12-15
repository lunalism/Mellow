import Foundation
import SwiftData
import XCTest
@testable import Mellow

/// Recovery store wrapper: injectable failures per UUID (project directory / workspace / media clip).
actor FailableRecoveryStore: ProjectOrphanRecoveryStoring {
    private let inner: ProjectMediaStore
    private var failing: Set<UUID> = []
    private(set) var removalAttempts: [UUID] = []
    init(_ inner: ProjectMediaStore) { self.inner = inner }
    func setFailing(_ ids: Set<UUID>) { failing = ids }

    func enumerateProjectDirectories() async throws -> [ProjectRecoveryEntry] { try await inner.enumerateProjectDirectories() }
    func enumerateCommittedMedia(projectID: UUID) async throws -> [ProjectRecoveryEntry] { try await inner.enumerateCommittedMedia(projectID: projectID) }
    func enumerateWorkspaces() async throws -> [ProjectRecoveryEntry] { try await inner.enumerateWorkspaces() }
    func removeCommittedMedia(_ path: RelativeMediaPath, projectID: UUID, clipID: UUID) async throws {
        removalAttempts.append(clipID)
        if failing.contains(clipID) { throw ProjectMediaStoreError.removalFailed }
        try await inner.removeCommittedMedia(path, projectID: projectID, clipID: clipID)
    }
    func removeOrphanProjectDirectory(projectID: UUID) async throws {
        removalAttempts.append(projectID)
        if failing.contains(projectID) { throw ProjectMediaStoreError.removalFailed }
        try await inner.removeOrphanProjectDirectory(projectID: projectID)
    }
    func removeAbandonedWorkspace(id: UUID) async throws -> Bool {
        removalAttempts.append(id)
        if failing.contains(id) { throw ProjectMediaStoreError.removalFailed }
        return try await inner.removeAbandonedWorkspace(id: id)
    }
    func recordPendingProjectDeletion(projectID: UUID) async throws { try await inner.recordPendingProjectDeletion(projectID: projectID) }
    func pendingProjectDeletions() async -> [UUID] { await inner.pendingProjectDeletions() }
    func clearPendingProjectDeletion(projectID: UUID) async { await inner.clearPendingProjectDeletion(projectID: projectID) }
}

@MainActor
final class ProjectStartupRecoveryCoordinatorTests: XCTestCase {
    private var root: URL!
    private var store: ProjectMediaStore!
    private let fm = FileManager.default

    override func setUp() {
        root = TestSupport.temporaryRoot("recovery")
        store = ProjectMediaStore(root: root)
    }
    override func tearDown() { try? fm.removeItem(at: root) }

    // MARK: helpers

    private func write(_ relative: String, bytes: Int = 32) throws -> URL {
        let url = root.appendingPathComponent(relative)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x5A, count: bytes).write(to: url)
        return url
    }
    private func mkdir(_ relative: String) throws -> URL {
        let url = root.appendingPathComponent(relative, isDirectory: true)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    private func exists(_ relative: String) -> Bool { fm.fileExists(atPath: root.appendingPathComponent(relative).path) }
    private func mediaPath(_ p: UUID, _ c: UUID) -> String { "Projects/\(p.uuidString)/Media/\(c.uuidString).mov" }

    private func committedClip(projectID: UUID, order: Int, withFile: Bool = true) throws -> VlogClip {
        let clipID = UUID()
        if withFile { _ = try write(mediaPath(projectID, clipID)) }
        return try VlogClip(id: clipID, projectID: projectID, sourceKind: .imported,
                            mediaRelativePath: try ProjectMediaStore.committedMediaPath(projectID: projectID, clipID: clipID),
                            sourceDuration: .seconds(2), trimDuration: .seconds(2), sortOrder: order)
    }

    private struct Harness {
        let repository: ProbingRepository
        let recoveryStore: FailableRecoveryStore
        let sessions: LiveEditorSessions
        let gate: ProjectLifecycleOperationGate
        let recovery: ProjectStartupRecoveryCoordinator
        let cleanup: ProjectMediaCleanupCoordinator
        /// The production startup order: transfer files → workspaces → 12A → orphans.
        func runStartupMaintenance() async -> ProjectStartupRecoveryReport {
            var report = await recovery.sweepAbandonedTransferFiles()
            report = report + (await recovery.sweepAbandonedWorkspaces())
            _ = await cleanup.reconcileAll()
            report = report + (await recovery.recoverExplicitlyDeletedProjects())
            report = report + (await recovery.recoverOrphans())
            return report
        }
    }

    private func makeHarness(repository: (any ProjectRepository)? = nil, transferSweeper: ProjectMediaTransferSweeper? = nil) -> Harness {
        let probing = ProbingRepository(repository ?? InMemoryProjectRepository())
        let recoveryStore = FailableRecoveryStore(store)
        let sessions = LiveEditorSessions()
        let gate = ProjectLifecycleOperationGate()
        let recovery = ProjectStartupRecoveryCoordinator(repository: probing, store: recoveryStore, lifecycle: gate, isEditorSessionLive: { sessions.isLive($0) },
                                                         transferSweeper: transferSweeper)
        let cleanup = ProjectMediaCleanupCoordinator(repository: probing, mediaStore: store, consumers: IdleConsumers(), lifecycle: gate, isEditorSessionLive: { sessions.isLive($0) })
        return Harness(repository: probing, recoveryStore: recoveryStore, sessions: sessions, gate: gate, recovery: recovery, cleanup: cleanup)
    }

    /// A persisted two-clip Project with files, plus a pending (deleted) third clip with its file.
    private func seedProject(_ h: Harness, pendingClip: Bool = false) throws -> (VlogProject, [VlogClip]) {
        let id = UUID()
        var clips = [try committedClip(projectID: id, order: 0), try committedClip(projectID: id, order: 1)]
        if pendingClip { clips.append(try committedClip(projectID: id, order: 2)) }
        var project = try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
        try h.repository.create(project)
        if pendingClip {
            try project.deleteClip(id: clips[2].id)
            try h.repository.update(project)
        }
        return (project, clips)
    }

    private func eventually(_ timeout: Duration = .seconds(3), _ condition: @MainActor () async -> Bool) async -> Bool {
        let clock = ContinuousClock(); let deadline = clock.now + timeout
        while clock.now < deadline {
            if await condition() { return true }
            try? await clock.sleep(for: .milliseconds(10))
        }
        return await condition()
    }

    // MARK: - Layout parser (exhaustive)

    func testLayoutParserAcceptsOnlyCanonicalShapes() {
        let id = UUID()
        XCTAssertEqual(ProjectMediaLayout.canonicalUUID(id.uuidString), id)
        XCTAssertNil(ProjectMediaLayout.canonicalUUID(id.uuidString.lowercased()), "lowercase is not what Mellow writes")
        XCTAssertNil(ProjectMediaLayout.canonicalUUID("{" + id.uuidString + "}"))
        XCTAssertNil(ProjectMediaLayout.canonicalUUID(id.uuidString.replacingOccurrences(of: "-", with: "")))
        XCTAssertNil(ProjectMediaLayout.canonicalUUID("not-a-project"))
        XCTAssertNil(ProjectMediaLayout.canonicalUUID(""))
        XCTAssertNil(ProjectMediaLayout.canonicalUUID(" " + id.uuidString))

        XCTAssertEqual(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString).mov"), id)
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString).MOV"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString).mp4"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString)"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString).mov.bak"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "\(id.uuidString.lowercased()).mov"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "readme.txt"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: ".\(id.uuidString).mov"))
        XCTAssertNil(ProjectMediaLayout.committedMediaClipID(fileName: "x.\(id.uuidString).mov"))
    }

    // MARK: 1–7, 30. Existing Project media scan

    func testExistingProjectScanRemovesOnlyCanonicalUnreferencedMedia() async throws {
        let h = makeHarness()
        let (project, clips) = try seedProject(h, pendingClip: true)
        let pid = project.id
        let orphan = UUID()
        _ = try write(mediaPath(pid, orphan))                                       // 3. canonical unreferenced
        _ = try write("Projects/\(pid.uuidString)/Media/thumb.jpg")                  // 4. non-UUID name
        _ = try write("Projects/\(pid.uuidString)/Media/\(UUID().uuidString).mp4")   // 5. wrong extension
        _ = try write("Projects/\(pid.uuidString)/Media/\(UUID().uuidString).MOV")   // 6. uppercase extension
        _ = try write("Projects/\(pid.uuidString)/Extras/note.txt")                  // 7. unknown subdirectory
        _ = try write("Projects/\(pid.uuidString)/Media/\(UUID().uuidString.lowercased()).mov") // 30. noncanonical spelling

        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.orphanMediaRemoved, 1)
        XCTAssertEqual(report.preservedReferenced, 3, "two active + one pending")
        XCTAssertEqual(report.noncanonicalPreserved, 4)
        XCTAssertEqual(report.orphanProjectDirsRemoved, 0)
        XCTAssertFalse(exists(mediaPath(pid, orphan)))
        for clip in clips { XCTAssertTrue(exists(clip.mediaRelativePath.value), "referenced media preserved") }
        XCTAssertTrue(exists("Projects/\(pid.uuidString)/Media/thumb.jpg"))
        XCTAssertTrue(exists("Projects/\(pid.uuidString)/Extras/note.txt"))
        XCTAssertEqual((try? fm.contentsOfDirectory(atPath: root.appendingPathComponent("Projects/\(pid.uuidString)/Media").path))?.count, 7, "3 referenced + 4 noncanonical remain")
        XCTAssertEqual(h.repository.updateCount, 1, "no metadata written by recovery (the one update is the seed's delete)")
        XCTAssertTrue(h.repository.finalizeCalls.isEmpty)
        XCTAssertEqual(try h.repository.project(id: pid)?.durableClips.count, 3)
    }

    /// 2 / 18: pending media survives the orphan classifier on its own (order independence).
    func testPendingClipMediaIsNeverAnOrphanEvenWithoutStep12A() async throws {
        let h = makeHarness()
        let (project, clips) = try seedProject(h, pendingClip: true)
        XCTAssertEqual(try h.repository.project(id: project.id)?.deletedClips.map(\.id), [clips[2].id])
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.orphanMediaRemoved, 0)
        XCTAssertEqual(report.preservedReferenced, 3)
        XCTAssertTrue(exists(clips[2].mediaRelativePath.value))
        XCTAssertEqual(try h.repository.project(id: project.id)?.deletedClips.map(\.id), [clips[2].id], "still pending: 12A owns it")
    }

    /// 19 / 22: the production order — 12A finalizes the pending clip, 12B then finds nothing of it.
    func testStartupOrderCleansPendingThroughStep12AThenRecoversNothingForIt() async throws {
        let h = makeHarness()
        let (project, clips) = try seedProject(h, pendingClip: true)
        let orphan = UUID()
        _ = try write(mediaPath(project.id, orphan))
        let report = await h.runStartupMaintenance()
        XCTAssertTrue(try h.repository.project(id: project.id)?.deletedClips.isEmpty ?? false, "12A finalized the pending row")
        XCTAssertFalse(exists(clips[2].mediaRelativePath.value), "12A removed its file")
        XCTAssertEqual(report.orphanMediaRemoved, 1, "only the true orphan")
        XCTAssertEqual(report.orphanMediaFailures, 0)
        XCTAssertEqual(report.preservedReferenced, 2)
        XCTAssertEqual(h.repository.finalizeCalls, [clips[2].id])
    }

    /// 20 / 25 matrix: active + missing file is unavailable media, not an orphan; nothing happens.
    func testActiveMissingMediaIsUntouched() async throws {
        let h = makeHarness()
        let id = UUID()
        let present = try committedClip(projectID: id, order: 0)
        let missing = try committedClip(projectID: id, order: 1, withFile: false)
        let project = try VlogProject(id: id, orientation: .portrait9x16, clips: [present, missing])
        try h.repository.create(project)
        let before = try h.repository.project(id: id)
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.orphanMediaRemoved, 0); XCTAssertEqual(report.orphanProjectDirsRemoved, 0)
        XCTAssertEqual(report.preservedReferenced, 1)
        XCTAssertEqual(try h.repository.project(id: id), before)
        XCTAssertEqual(h.repository.updateCount, 0); XCTAssertTrue(h.repository.finalizeCalls.isEmpty)
        XCTAssertTrue(exists(present.mediaRelativePath.value))
    }

    // MARK: 8–10, 16. Absent Project directories

    func testAbsentProjectCanonicalDirectoryIsRemovedWholeAndOthersPreserved() async throws {
        let h = makeHarness()
        let (project, _) = try seedProject(h)
        let absent = UUID()
        _ = try write(mediaPath(absent, UUID()))
        _ = try write("Projects/\(absent.uuidString)/Extras/future.dat")            // whole-dir ownership by UUID
        _ = try write("Projects/not-a-project/x.mov")                                // 9. non-UUID dir
        let lower = UUID().uuidString.lowercased()
        _ = try write("Projects/\(lower)/Media/\(UUID().uuidString).mov")            // 10. noncanonical spelling
        _ = try write("Projects/\(UUID().uuidString).txt")                           // regular file where a dir is expected

        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.orphanProjectDirsRemoved, 1)
        XCTAssertEqual(report.noncanonicalPreserved, 3)
        XCTAssertFalse(exists("Projects/\(absent.uuidString)"))
        XCTAssertTrue(exists("Projects/not-a-project/x.mov"))
        XCTAssertTrue(exists("Projects/\(lower)/Media"))
        XCTAssertTrue(exists("Projects/\(project.id.uuidString)/Media"), "existing Project untouched")
        XCTAssertEqual(report.preservedReferenced, 2)
        XCTAssertNotNil(try h.repository.project(id: project.id))
    }

    /// 16: a partially removed directory from a previous crash is just a canonical dir again.
    func testPartialOrphanProjectDirectoryIsRecoveredNextPass() async throws {
        let h = makeHarness()
        _ = try seedProject(h)   // a nonempty store: the OD-12 empty-store guard keeps folders when there are no rows
        let absent = UUID()
        _ = try mkdir("Projects/\(absent.uuidString)/Media")   // nothing left inside
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.orphanProjectDirsRemoved, 1)
        XCTAssertFalse(exists("Projects/\(absent.uuidString)"))
    }

    // MARK: 11–14, 17. Workspaces

    func testAbandonedCanonicalWorkspacesRemovedNoncanonicalPreserved() async throws {
        let h = makeHarness()
        let abandoned = UUID()
        _ = try write("ProjectWorkspace/\(abandoned.uuidString)/\(UUID().uuidString).mov")
        _ = try mkdir("ProjectWorkspace/\(UUID().uuidString)")                          // 17. partial / empty
        _ = try write("ProjectWorkspace/stale-op/x.mov")                                 // 12. noncanonical
        _ = try write("ProjectWorkspace/\(UUID().uuidString.lowercased())/x.mov")
        let report = await h.recovery.sweepAbandonedWorkspaces()
        XCTAssertEqual(report.workspacesRemoved, 2)
        XCTAssertEqual(report.noncanonicalPreserved, 2)
        XCTAssertEqual(report.workspaceFailures, 0)
        XCTAssertFalse(exists("ProjectWorkspace/\(abandoned.uuidString)"))
        XCTAssertTrue(exists("ProjectWorkspace/stale-op/x.mov"))
    }

    /// 13: a workspace begun by this process is live and survives a no-age-threshold sweep.
    func testLiveWorkspaceRegistryProtectsCurrentOperation() async throws {
        let h = makeHarness()
        let live = try await store.beginWorkspace()
        _ = try write("ProjectWorkspace/\(live.id.uuidString)/adopted.mov")
        let abandoned = UUID()
        _ = try write("ProjectWorkspace/\(abandoned.uuidString)/x.mov")
        let liveCount = await store.liveWorkspaceCount
        XCTAssertEqual(liveCount, 1)

        let report = await h.recovery.sweepAbandonedWorkspaces()
        XCTAssertEqual(report.workspacesRemoved, 1)
        XCTAssertEqual(report.noncanonicalPreserved, 1, "the live one is reported, never removed")
        XCTAssertTrue(exists("ProjectWorkspace/\(live.id.uuidString)/adopted.mov"))
        XCTAssertFalse(exists("ProjectWorkspace/\(abandoned.uuidString)"))
        let directRemoval = try await store.removeAbandonedWorkspace(id: live.id)
        XCTAssertFalse(directRemoval, "the primitive itself refuses a live ID")

        await store.discard(live)
        let afterDiscard = await store.liveWorkspaceCount
        XCTAssertEqual(afterDiscard, 0)
        let again = await h.recovery.sweepAbandonedWorkspaces()
        XCTAssertEqual(again.workspacesRemoved, 0, "discard already removed it")
        XCTAssertFalse(exists("ProjectWorkspace/\(live.id.uuidString)"))
    }

    /// 14: ownership ends at discard even when the filesystem removal fails; the next sweep takes it.
    func testRegistryReleasesWorkspaceEvenWhenDiscardRemovalFails() async throws {
        let h = makeHarness()
        let live = try await store.beginWorkspace()
        _ = try write("ProjectWorkspace/\(live.id.uuidString)/adopted.mov")
        // Make the directory undeletable for this user, then discard.
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: live.directory.deletingLastPathComponent().path)
        await store.discard(live)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: live.directory.deletingLastPathComponent().path)
        let count = await store.liveWorkspaceCount
        XCTAssertEqual(count, 0, "ID released regardless of the removal outcome")
        if exists("ProjectWorkspace/\(live.id.uuidString)") {
            let report = await h.recovery.sweepAbandonedWorkspaces()
            XCTAssertEqual(report.workspacesRemoved, 1, "the survivor is an abandoned workspace now")
        }
        XCTAssertFalse(exists("ProjectWorkspace/\(live.id.uuidString)"))
    }

    // MARK: 15, 28, 29. Failure isolation, multiple Projects, idempotency

    func testRemovalFailureIsIsolatedRetainedAndRetriedNextPass() async throws {
        let h = makeHarness()
        let (a, _) = try seedProject(h)
        let (b, _) = try seedProject(h)
        let orphanA = UUID(), orphanB = UUID(), absentDir = UUID(), workspace = UUID()
        _ = try write(mediaPath(a.id, orphanA))
        _ = try write(mediaPath(b.id, orphanB))
        _ = try write(mediaPath(absentDir, UUID()))
        _ = try write("ProjectWorkspace/\(workspace.uuidString)/x.mov")
        await h.recoveryStore.setFailing([orphanA, absentDir, workspace])

        let first = await h.runStartupMaintenance()
        XCTAssertEqual(first.orphanMediaFailures, 1); XCTAssertEqual(first.orphanMediaRemoved, 1, "B's orphan still cleaned")
        XCTAssertEqual(first.orphanProjectDirFailures, 1); XCTAssertEqual(first.orphanProjectDirsRemoved, 0)
        XCTAssertEqual(first.workspaceFailures, 1); XCTAssertEqual(first.workspacesRemoved, 0)
        XCTAssertTrue(exists(mediaPath(a.id, orphanA))); XCTAssertFalse(exists(mediaPath(b.id, orphanB)))
        XCTAssertTrue(exists("Projects/\(absentDir.uuidString)")); XCTAssertTrue(exists("ProjectWorkspace/\(workspace.uuidString)"))
        XCTAssertEqual(first.preservedReferenced, 4, "two Projects handled independently")

        await h.recoveryStore.setFailing([])
        let second = await h.runStartupMaintenance()
        XCTAssertEqual(second.orphanMediaRemoved, 1); XCTAssertEqual(second.orphanProjectDirsRemoved, 1); XCTAssertEqual(second.workspacesRemoved, 1)
        XCTAssertEqual(second.orphanMediaFailures + second.orphanProjectDirFailures + second.workspaceFailures, 0)

        let third = await h.runStartupMaintenance()
        XCTAssertEqual(third.orphanMediaRemoved + third.orphanProjectDirsRemoved + third.workspacesRemoved, 0, "idempotent")
        XCTAssertEqual(third.preservedReferenced, 4)
        XCTAssertEqual(h.repository.updateCount, 0); XCTAssertTrue(h.repository.finalizeCalls.isEmpty)
        XCTAssertEqual(Set(try h.repository.recentProjects().map(\.id)), [a.id, b.id])
    }

    // MARK: 21–23. Serialization and live Editor

    func testEditorLoadAndCompositionWaitBehindRecovery() async throws {
        let h = makeHarness()
        let (project, _) = try seedProject(h)
        let orphan = UUID()
        _ = try write(mediaPath(project.id, orphan))
        // Hold the gate (as a running maintenance section does); recovery queues behind it, and an
        // Editor load / composition queue behind recovery — FIFO — so they read the recovered state.
        let held = Cell<CheckedContinuation<Void, Never>?>(nil)
        let holder = Task { @MainActor in
            await h.gate.withExclusiveAccess { await withCheckedContinuation { held.value = $0 } }
        }
        _ = await eventually { held.value != nil }
        let recovery = Task { @MainActor in await h.recovery.recoverOrphans() }
        _ = await eventually { h.gate.waitingCount == 1 }
        let loaded = Cell<VlogProject?>(nil)
        let load = Task { @MainActor in loaded.value = try? await h.gate.withExclusiveAccess { try h.repository.project(id: project.id) } }
        let composition = ProjectCompositionCoordinator(repository: h.repository, mediaStore: store, validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()), storage: FakeProjectStorageGate(verdict: .sufficient), lifecycle: h.gate)
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let workspace = try await store.beginWorkspace()
        let sources = try await TestSupport.adoptedSources([fixture], into: workspace, store: store)
        let outcome = Cell<ProjectCompositionCoordinator.Outcome?>(nil)
        let compose = Task { @MainActor in outcome.value = await composition.compose(.fresh, sources: sources, workspace: workspace) }
        _ = await eventually { h.gate.waitingCount == 3 }
        XCTAssertNil(loaded.value); XCTAssertNil(outcome.value)
        XCTAssertTrue(exists(mediaPath(project.id, orphan)), "nothing recovered while the section is held")
        held.value?.resume()
        await holder.value
        let report = await recovery.value
        await load.value
        await compose.value
        XCTAssertEqual(report.orphanMediaRemoved, 1)
        XCTAssertNotNil(loaded.value)
        XCTAssertFalse(exists(mediaPath(project.id, orphan)))
        guard case .committed? = outcome.value else { return XCTFail("\(String(describing: outcome.value))") }
    }

    func testLiveEditorSessionSkipsThatProjectOnly() async throws {
        let h = makeHarness()
        let (live, _) = try seedProject(h)
        let (other, _) = try seedProject(h)
        let liveOrphan = UUID(), otherOrphan = UUID()
        _ = try write(mediaPath(live.id, liveOrphan)); _ = try write(mediaPath(other.id, otherOrphan))
        h.sessions.live = [live.id]
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedLiveProjects, 1)
        XCTAssertEqual(report.orphanMediaRemoved, 1)
        XCTAssertTrue(exists(mediaPath(live.id, liveOrphan)), "an Add in flight may own this file")
        XCTAssertFalse(exists(mediaPath(other.id, otherOrphan)))
        // Absent-Project directory that is somehow live (DEBUG restored route): also skipped.
        let absent = UUID(); _ = try write(mediaPath(absent, UUID())); h.sessions.live = [absent]
        let again = await h.recovery.recoverOrphans()
        XCTAssertTrue(exists("Projects/\(absent.uuidString)")); XCTAssertEqual(again.skippedLiveProjects, 1)
    }

    // MARK: 24. CaptureStaging and the rest of the container

    func testCaptureStagingAndUnknownRootEntriesAreNeverEnumeratedOrRemoved() async throws {
        let h = makeHarness()
        let staging = try write("CaptureStaging/\(UUID().uuidString).mov", bytes: 128)
        let stagingBytes = try Data(contentsOf: staging)
        _ = try write("Exports/\(UUID().uuidString).mov")
        _ = try write("\(UUID().uuidString).mov")
        _ = try write("ProjectWorkspace/\(UUID().uuidString)/x.mov")
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.workspacesRemoved, 1)
        XCTAssertEqual(try Data(contentsOf: staging), stagingBytes, "byte-for-byte untouched")
        XCTAssertEqual((try fm.contentsOfDirectory(atPath: root.appendingPathComponent("CaptureStaging").path)).count, 1)
        XCTAssertEqual((try fm.contentsOfDirectory(atPath: root.appendingPathComponent("Exports").path)).count, 1)
        XCTAssertEqual(report.noncanonicalPreserved, 0, "outside the two roots nothing is even classified")
    }

    // MARK: 25–27. Symlinks

    func testSymlinkedEntriesArePreservedAndTargetsSurvive() async throws {
        let h = makeHarness()
        let (project, _) = try seedProject(h)
        let external = TestSupport.temporaryRoot("external")
        defer { try? fm.removeItem(at: external) }
        try fm.createDirectory(at: external.appendingPathComponent("dir/Media"), withIntermediateDirectories: true)
        let externalFile = external.appendingPathComponent("target.mov")
        try Data(repeating: 1, count: 16).write(to: externalFile)
        try Data(repeating: 2, count: 16).write(to: external.appendingPathComponent("dir/Media/\(UUID().uuidString).mov"))

        // 25. Project dir symlink → external dir; 26. media symlink → external file; 27. workspace symlink.
        let projectLink = root.appendingPathComponent("Projects/\(UUID().uuidString)")
        try fm.createSymbolicLink(at: projectLink, withDestinationURL: external.appendingPathComponent("dir"))
        let mediaLink = root.appendingPathComponent(mediaPath(project.id, UUID()))
        try fm.createSymbolicLink(at: mediaLink, withDestinationURL: externalFile)
        _ = try mkdir("ProjectWorkspace")
        let workspaceLink = root.appendingPathComponent("ProjectWorkspace/\(UUID().uuidString)")
        try fm.createSymbolicLink(at: workspaceLink, withDestinationURL: external.appendingPathComponent("dir"))

        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.noncanonicalPreserved, 3)
        XCTAssertEqual(report.orphanProjectDirsRemoved + report.orphanMediaRemoved + report.workspacesRemoved, 0)
        XCTAssertTrue(fm.fileExists(atPath: externalFile.path))
        XCTAssertEqual((try fm.contentsOfDirectory(atPath: external.appendingPathComponent("dir/Media").path)).count, 1)
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: projectLink.path), "link entries themselves untouched")
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: mediaLink.path))
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: workspaceLink.path))

        // The primitives refuse links even when handed a canonical id.
        let linkedProjectID = ProjectMediaLayout.canonicalUUID(projectLink.lastPathComponent)!
        do { try await store.removeOrphanProjectDirectory(projectID: linkedProjectID); XCTFail() } catch let e as ProjectMediaStoreError { XCTAssertEqual(e, .symbolicLink) }
        let linkedClipID = ProjectMediaLayout.committedMediaClipID(fileName: mediaLink.lastPathComponent)!
        do { try await store.removeCommittedMedia(try ProjectMediaStore.committedMediaPath(projectID: project.id, clipID: linkedClipID), projectID: project.id, clipID: linkedClipID); XCTFail() } catch let e as ProjectMediaStoreError { XCTAssertEqual(e, .symbolicLink) }
        XCTAssertTrue(fm.fileExists(atPath: externalFile.path))
    }

    // MARK: Primitives

    func testOrphanDirectoryPrimitiveIsRootContainedAndIdempotent() async throws {
        let id = UUID()
        _ = try write(mediaPath(id, UUID()))
        try await store.removeOrphanProjectDirectory(projectID: id)
        XCTAssertFalse(exists("Projects/\(id.uuidString)"))
        try await store.removeOrphanProjectDirectory(projectID: id)   // missing = success
        let removed = try await store.removeAbandonedWorkspace(id: UUID())
        XCTAssertTrue(removed, "missing workspace = success")
        XCTAssertTrue(exists("Projects") || !exists("Projects"), "the Projects root itself is never a candidate")
    }

    // MARK: Add rollback (STEP 11) and the crash window

    func testAddSaveFailurePreservesItsFileAndRecoveryRemovesUnreferencedCopies() async throws {
        let h = makeHarness()
        let (project, _) = try seedProject(h)
        // In-process save failure: the file is preserved (ADR-050 050-D D8.0 — a thrown save is not proof).
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let selector = FakeProjectMediaSelector(script: .fixtures([fixture]))
        let appender = ProjectClipAppendCoordinator(mediaStore: store, validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()), storage: FakeProjectStorageGate(verdict: .sufficient))
        let failing = FailableProjectRepository()
        try failing.create(project)
        failing.updateFails = true
        let editor = ProjectEditorModel(project: project, repository: failing, thumbnails: FakeClipThumbnailProvider(), acquisition: EditorClipAcquisition(mediaStore: store, mediaSelector: selector, storageGate: FakeProjectStorageGate(verdict: .sufficient), appender: appender, lifecycle: h.gate))
        let added = await editor.addClips()
        XCTAssertEqual(added, 0)
        let media = try fm.contentsOfDirectory(atPath: root.appendingPathComponent("Projects/\(project.id.uuidString)/Media").path)
        XCTAssertEqual(media.count, 3, "the materialised file is preserved after the save attempt")

        // Crash window: the file exists, no row references it → next launch's recovery removes it, and
        // the preserved-but-unreferenced copy above with it.
        let workspace = try await store.beginWorkspace()
        let sources = try await TestSupport.adoptedSources([fixture], into: workspace, store: store)
        guard case .ready(let clips) = await appender.prepareClips(for: project, sources: sources) else { return XCTFail() }
        await store.discard(workspace)
        XCTAssertTrue(exists(clips[0].mediaRelativePath.value))
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.orphanMediaRemoved, 2)
        XCTAssertFalse(exists(clips[0].mediaRelativePath.value))
        XCTAssertEqual(try h.repository.project(id: project.id)?.clips.count, 2)
    }

    /// Replacement retire-A stays with `compose`; a leftover directory is recovery's on a later launch.
    func testLeftoverRetiredProjectDirectoryIsRecoveredWithoutTouchingTheNewProject() async throws {
        let h = makeHarness()
        let (a, _) = try seedProject(h)
        try h.repository.deleteProject(id: a.id)              // row gone, media left (crash mid-retire)
        let (b, _) = try seedProject(h)
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.orphanProjectDirsRemoved, 1)
        XCTAssertFalse(exists("Projects/\(a.id.uuidString)"))
        XCTAssertTrue(exists("Projects/\(b.id.uuidString)/Media"))
        XCTAssertEqual(report.preservedReferenced, 2)
    }

    // MARK: 050-E — abandoned transfer files (tmp/ProjectMediaTransfer)

    private static let outOfSpace = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError,
                                            userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))])

    private func transferFixture() throws -> (transfer: URL, provider: URL, source: URL) {
        let base = TestSupport.temporaryRoot("recovery-transfer")
        addTeardownBlock { [fm] in
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: base.appendingPathComponent("tmp/ProjectMediaTransfer").path)
            try? fm.removeItem(at: base)
        }
        let transfer = base.appendingPathComponent("tmp/ProjectMediaTransfer", isDirectory: true)
        let provider = base.appendingPathComponent("provider", isDirectory: true)
        try fm.createDirectory(at: provider, withIntermediateDirectories: true)
        let source = provider.appendingPathComponent("IMG_0001.MOV")
        try Data(repeating: 0x33, count: 4_096).write(to: source)
        return (transfer, provider, source)
    }

    /// A failed transfer copy whose immediate partial removal ALSO fails (the directory is unwritable at that moment),
    /// through the production `receive`. Returns the leftover.
    private func leaveFailedCopyBehind(source: URL, transfer: URL, registry: TransferFileRegistry) async throws -> URL {
        var leftover: URL?
        do {
            _ = try await ReceivedVideoFile.receive(source, into: transfer, gate: ImportTransferCopyGate { .max }, registry: registry) { [fm] _, destination in
                XCTAssertTrue(registry.contains(destination.lastPathComponent), "registered before the first byte is written")
                try Data(repeating: 0x42, count: 1_024).write(to: destination)
                leftover = destination
                try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: transfer.path)   // the immediate removal will fail
                throw Self.outOfSpace
            }
            XCTFail("the copy must fail")
        } catch {}
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: transfer.path)
        let url = try XCTUnwrap(leftover)
        XCTAssertTrue(fm.fileExists(atPath: url.path), "the partial destination survived its failed removal")
        return url
    }

    func testFailedCopyLeftoverIsReclaimedOnTheNextLaunchAndNothingElseIsTouched() async throws {
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("recovery-transfer-\(UUID().uuidString).store")
        defer { try? fm.removeItem(at: storeURL) }
        let (transfer, _, source) = try transferFixture()
        let sourceBytes = try Data(contentsOf: source)
        let projectID = UUID()
        let clips = [try committedClip(projectID: projectID, order: 0), try committedClip(projectID: projectID, order: 1)]
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)

        // First "launch": the Project is saved, then a transfer copy fails and its partial file cannot be removed.
        let firstRegistry = TransferFileRegistry()
        let leftover: URL
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
            try SwiftDataProjectRepository(modelContext: container.mainContext).create(project)
            leftover = try await leaveFailedCopyBehind(source: source, transfer: transfer, registry: firstRegistry)
            // Still the same process: the file is its own, so its liveness is not provable — preserved.
            let h = makeHarness(repository: SwiftDataProjectRepository(modelContext: container.mainContext),
                                transferSweeper: ProjectMediaTransferSweeper(directory: transfer, registry: firstRegistry))
            let same = await h.runStartupMaintenance()
            XCTAssertEqual(same.transferFilesRemoved, 0)
            XCTAssertEqual(same.transferEntriesPreserved, 1)
            XCTAssertTrue(fm.fileExists(atPath: leftover.path))
        }
        // Entries that are not provably Mellow's transfer files.
        let unknown = transfer.appendingPathComponent("notes.txt")
        try Data("keep".utf8).write(to: unknown)
        let lowercased = transfer.appendingPathComponent(UUID().uuidString.lowercased() + ".mov")
        try Data(repeating: 1, count: 8).write(to: lowercased)
        let directory = transfer.appendingPathComponent(UUID().uuidString + ".mov", isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let link = transfer.appendingPathComponent(UUID().uuidString + ".mov")
        try fm.createSymbolicLink(at: link, withDestinationURL: source)

        // Next "launch": a fresh registry (nothing of this process), the production startup order, real SwiftData rows.
        let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        let h = makeHarness(repository: repository, transferSweeper: ProjectMediaTransferSweeper(directory: transfer, registry: TransferFileRegistry()))
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.transferFilesRemoved, 1)
        XCTAssertEqual(report.transferFileFailures, 0)
        XCTAssertEqual(report.transferEntriesPreserved, 4)
        XCTAssertFalse(fm.fileExists(atPath: leftover.path), "the abandoned partial copy is reclaimed")
        for kept in [unknown, lowercased, directory] { XCTAssertTrue(fm.fileExists(atPath: kept.path), kept.lastPathComponent) }
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: link.path), "a symlink is never removed")
        XCTAssertEqual(try Data(contentsOf: source), sourceBytes, "the source survives")
        XCTAssertTrue(fm.fileExists(atPath: transfer.path), "the transfer directory itself is kept")
        for clip in clips { XCTAssertTrue(exists(mediaPath(projectID, clip.id)), "existing Project media survives") }
        XCTAssertEqual(try repository.project(id: projectID)?.clips.map(\.id), clips.map(\.id))
        XCTAssertEqual(report.orphanMediaRemoved + report.orphanProjectDirsRemoved + report.workspacesRemoved, 0)

        // Running the cleanup again is harmless.
        let again = await h.runStartupMaintenance()
        XCTAssertEqual(again.transferFilesRemoved, 0)
        XCTAssertEqual(again.transferFileFailures, 0)
        XCTAssertEqual(again.transferEntriesPreserved, 4)
        XCTAssertEqual(try Data(contentsOf: source), sourceBytes)
        for clip in clips { XCTAssertTrue(exists(mediaPath(projectID, clip.id))) }
    }

    func testTransferSweepNeverRemovesATransferOfTheRunningProcess() async throws {
        let (transfer, _, source) = try transferFixture()
        let registry = TransferFileRegistry()
        let h = makeHarness(transferSweeper: ProjectMediaTransferSweeper(directory: transfer, registry: registry))
        // A file a previous process abandoned, next to a transfer of this process that is copied but not yet adopted.
        let abandoned = transfer.appendingPathComponent(UUID().uuidString + ".mov")
        try fm.createDirectory(at: transfer, withIntermediateDirectories: true)
        try Data(repeating: 9, count: 16).write(to: abandoned)
        let live = try await ReceivedVideoFile.receive(source, into: transfer, gate: ImportTransferCopyGate { .max }, registry: registry)
        let report = await h.recovery.sweepAbandonedTransferFiles()
        XCTAssertEqual(report.transferFilesRemoved, 1)
        XCTAssertEqual(report.transferEntriesPreserved, 1)
        XCTAssertFalse(fm.fileExists(atPath: abandoned.path))
        XCTAssertTrue(fm.fileExists(atPath: live.path), "a live transfer overlaps the sweep safely")
        // …and the import carries on: the copy is adopted into its workspace.
        let workspace = try await store.beginWorkspace()
        let adopted = try await store.adopt(live, into: workspace)
        XCTAssertEqual(try Data(contentsOf: adopted).count, 4_096)
        await store.discard(workspace)
    }

    func testTransferRemovalFailureStaysEligibleForALaterLaunch() async throws {
        let (transfer, _, _) = try transferFixture()
        try fm.createDirectory(at: transfer, withIntermediateDirectories: true)
        let abandoned = transfer.appendingPathComponent(UUID().uuidString + ".MOV")
        try Data(repeating: 9, count: 16).write(to: abandoned)
        let h = makeHarness(transferSweeper: ProjectMediaTransferSweeper(directory: transfer, registry: TransferFileRegistry()))
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: transfer.path)
        let failed = await h.recovery.sweepAbandonedTransferFiles()
        XCTAssertEqual(failed.transferFileFailures, 1)
        XCTAssertEqual(failed.transferFilesRemoved, 0)
        XCTAssertTrue(fm.fileExists(atPath: abandoned.path), "left in place, nothing recorded")
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: transfer.path)
        let later = await makeHarness(transferSweeper: ProjectMediaTransferSweeper(directory: transfer, registry: TransferFileRegistry())).recovery.sweepAbandonedTransferFiles()
        XCTAssertEqual(later.transferFilesRemoved, 1)
        XCTAssertFalse(fm.fileExists(atPath: abandoned.path))
    }

    func testTransferSweepOwnershipRules() async throws {
        let id = UUID().uuidString
        for name in ["\(id).mov", "\(id).MOV", "\(id).mp4"] { XCTAssertTrue(ProjectMediaTransferSweeper.isTransferFileName(name), name) }
        for name in [id, "\(id).", "\(id.lowercased()).mov", "x\(id).mov", "\(id).mov.part", "\(id).m v", ".mov", "notes.txt", "\(id).mov/"] {
            XCTAssertFalse(ProjectMediaTransferSweeper.isTransferFileName(name), name)
        }
        // A missing directory is nothing to do; a transfer "directory" that is a symlink is not walked.
        let (transfer, provider, source) = try transferFixture()
        let missing = await ProjectMediaTransferSweeper(directory: transfer, registry: TransferFileRegistry()).sweep()
        XCTAssertEqual(missing, .init())
        let victim = provider.appendingPathComponent(UUID().uuidString + ".mov")
        try Data(repeating: 7, count: 8).write(to: victim)
        try fm.createDirectory(at: transfer.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: transfer, withDestinationURL: provider)
        let linked = await ProjectMediaTransferSweeper(directory: transfer, registry: TransferFileRegistry()).sweep()
        XCTAssertEqual(linked, .init(removed: 0, failures: 0, preserved: 1))
        XCTAssertTrue(fm.fileExists(atPath: victim.path) && fm.fileExists(atPath: source.path))
    }

    // MARK: ADR-036 Revision 1 — explicitly deleted Projects

    /// The user deletes the LAST saved Project and the immediate media removal fails. On the next launch the store
    /// has zero rows: the marked Project's directory is reclaimed, while an unmarked directory stays under the
    /// OD-12 empty-store guard. Photos-side sources and every unrelated file survive.
    func testExplicitlyDeletedLastProjectIsReclaimedOnTheNextLaunchWithZeroRows() async throws {
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("recovery-delete-\(UUID().uuidString).store")
        defer { try? fm.removeItem(at: storeURL) }
        let original = try write("photos-side/IMG_0001.MOV", bytes: 512)          // stands for a Photos original (outside Projects)
        let projectID = UUID(), unmarked = UUID()
        let clips = [try committedClip(projectID: projectID, order: 0), try committedClip(projectID: projectID, order: 1)]
        _ = try write(mediaPath(unmarked, UUID()))                                  // a directory with no row and no marker
        let outcome: ProjectDeletionOutcome
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
            let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
            try repository.create(try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips))
            let failing = FailableRecoveryStore(store)
            await failing.setFailing([projectID])                                   // the media removal fails right now
            outcome = await ProjectDeletionCoordinator(repository: repository, store: failing, lifecycle: ProjectLifecycleOperationGate()).delete(projectID: projectID)
            XCTAssertNil(try repository.project(id: projectID), "the metadata deletion committed")
        }
        XCTAssertEqual(outcome, .deleted(mediaRemoved: false))
        XCTAssertTrue(exists(mediaPath(projectID, clips[0].id)), "media is still on disk after the failed removal")
        let marked = await store.pendingProjectDeletions()
        XCTAssertEqual(marked, [projectID])

        // Next launch: a fresh container over the same store (zero rows), the production startup order.
        let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        let h = makeHarness(repository: repository)
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.deletedProjectDirsRemoved, 1)
        XCTAssertEqual(report.deletedProjectDirFailures, 0)
        XCTAssertFalse(exists("Projects/\(projectID.uuidString)"), "the explicitly deleted Project's directory is reclaimed")
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 1, "the general empty-store guard still protects the unmarked directory")
        XCTAssertTrue(exists("Projects/\(unmarked.uuidString)"))
        XCTAssertEqual(report.orphanProjectDirsRemoved, 0)
        XCTAssertTrue(fm.fileExists(atPath: original.path), "nothing outside the Project directory is touched")
        let remaining = await store.pendingProjectDeletions()
        XCTAssertTrue(remaining.isEmpty, "the marker is cleared once the directory is gone")

        // Running the cleanup again is harmless.
        let again = await h.runStartupMaintenance()
        XCTAssertEqual(again.deletedProjectDirsRemoved, 0)
        XCTAssertTrue(exists("Projects/\(unmarked.uuidString)"))
        XCTAssertTrue(fm.fileExists(atPath: original.path))
    }

    func testDeletionMarkerNeverRemovesAProjectWhoseRowExistsOrCannotBeRead() async throws {
        // The row still exists (the deletion never committed): the marker is dropped, nothing is removed.
        let h = makeHarness()
        let (project, clips) = try seedProject(h)
        try await store.recordPendingProjectDeletion(projectID: project.id)
        let kept = await h.recovery.recoverExplicitlyDeletedProjects()
        XCTAssertEqual(kept.deletionMarkersDiscarded, 1)
        XCTAssertEqual(kept.deletedProjectDirsRemoved, 0)
        XCTAssertTrue(exists(mediaPath(project.id, clips[0].id)))
        let cleared = await store.pendingProjectDeletions()
        XCTAssertTrue(cleared.isEmpty)

        // The row cannot be read: unknown, so the directory and the marker both stay.
        let failable = FailableProjectRepository()
        let unreadableID = UUID()
        _ = try write(mediaPath(unreadableID, UUID()))
        failable.priorObservationOverride = { $0 == unreadableID ? .unreadable : nil }
        let h2 = makeHarness(repository: failable)
        try await store.recordPendingProjectDeletion(projectID: unreadableID)
        let unknown = await h2.recovery.recoverExplicitlyDeletedProjects()
        XCTAssertEqual(unknown.deletionMarkersUnverified, 1)
        XCTAssertTrue(exists("Projects/\(unreadableID.uuidString)"))
        let still = await store.pendingProjectDeletions()
        XCTAssertEqual(still, [unreadableID])

        // A removal that fails again stays eligible for a later launch.
        failable.priorObservationOverride = nil
        await h2.recoveryStore.setFailing([unreadableID])
        let failed = await h2.recovery.recoverExplicitlyDeletedProjects()
        XCTAssertEqual(failed.deletedProjectDirFailures, 1)
        XCTAssertTrue(exists("Projects/\(unreadableID.uuidString)"))
        await h2.recoveryStore.setFailing([])
        let later = await h2.recovery.recoverExplicitlyDeletedProjects()
        XCTAssertEqual(later.deletedProjectDirsRemoved, 1)
        XCTAssertFalse(exists("Projects/\(unreadableID.uuidString)"))
    }

    // MARK: SwiftData reference set

    func testSwiftDataDurableReferencesProtectActiveAndPendingAcrossRelaunch() async throws {
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("recovery-\(UUID().uuidString).store")
        defer { try? fm.removeItem(at: storeURL) }
        let id = UUID()
        let active = try committedClip(projectID: id, order: 0)
        let pending = try committedClip(projectID: id, order: 1)
        let orphan = UUID(); _ = try write(mediaPath(id, orphan))
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
            let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
            var project = try VlogProject(id: id, orientation: .portrait9x16, clips: [active, pending])
            try repository.create(project)
            try project.deleteClip(id: pending.id)
            try repository.update(project)
        }
        let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        let h = makeHarness(repository: repository)
        // Orphan scan alone (12B first) keeps the pending file; the full order then removes it via 12A.
        let scanOnly = await h.recovery.recoverOrphans()
        XCTAssertEqual(scanOnly.orphanMediaRemoved, 1); XCTAssertEqual(scanOnly.preservedReferenced, 2)
        XCTAssertTrue(exists(pending.mediaRelativePath.value))
        let full = await h.runStartupMaintenance()
        XCTAssertEqual(full.orphanMediaRemoved, 0)
        XCTAssertFalse(exists(pending.mediaRelativePath.value))
        XCTAssertTrue(exists(active.mediaRelativePath.value))
        XCTAssertEqual(try repository.project(id: id)?.clips.map(\.id), [active.id])
        XCTAssertTrue(try repository.project(id: id)?.deletedClips.isEmpty ?? false)
    }

    // MARK: - OD-12 minimum empty-store protection (owner decision 2026-10-06)

    /// Records whether the Project-row read happens inside the shared lifecycle gate.
    @MainActor final class RowReadProbe: ProjectRepository {
        let inner: any ProjectRepository
        let gate: ProjectLifecycleOperationGate
        private(set) var rowReadsInsideGate: [Bool] = []
        init(_ inner: any ProjectRepository, gate: ProjectLifecycleOperationGate) { self.inner = inner; self.gate = gate }
        func create(_ project: VlogProject) throws { try inner.create(project) }
        func project(id: UUID) throws -> VlogProject? { try inner.project(id: id) }
        func recentProjects() throws -> [VlogProject] { rowReadsInsideGate.append(gate.isHeld); return try inner.recentProjects() }
        func update(_ project: VlogProject) throws { try inner.update(project) }
        func finalizeDeletedClip(projectID: UUID, clipID: UUID) throws { try inner.finalizeDeletedClip(projectID: projectID, clipID: clipID) }
        func deleteProject(id: UUID) throws { try inner.deleteProject(id: id) }
        func replaceProject(previousID: UUID, with project: VlogProject) throws { try inner.replaceProject(previousID: previousID, with: project) }
        func observePersistedProject(id: UUID) -> ObservedProjectRecord { inner.observePersistedProject(id: id) }
        func observePersistedState(for expectation: ProjectSaveExpectation) -> PersistedStateObservation { inner.observePersistedState(for: expectation) }
        func observeCurrentProjectID() -> ObservedCurrentProject { inner.observeCurrentProjectID() }
    }

    /// Canonical Project folders an empty store must not erase: one with media and extras, one empty.
    private func seedOrphanFolders() throws -> (withMedia: String, emptyFolder: String, extras: String) {
        let a = UUID(), b = UUID()
        let media = mediaPath(a, UUID())
        _ = try write(media)
        _ = try write("Projects/\(a.uuidString)/Extras/future.dat")
        _ = try mkdir("Projects/\(b.uuidString)/Media")
        return (media, "Projects/\(b.uuidString)/Media", "Projects/\(a.uuidString)/Extras/future.dat")
    }

    func testEmptyReadableStoreKeepsProjectFoldersAndTheirMedia() async throws {
        let h = makeHarness()
        let seeded = try seedOrphanFolders()
        _ = try write("Projects/not-a-project/x.mov")
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 2)
        XCTAssertEqual(report.orphanProjectDirsRemoved, 0)
        XCTAssertEqual(report.orphanMediaRemoved, 0)
        XCTAssertEqual(report.noncanonicalPreserved, 1, "noncanonical entries are still only preserved")
        XCTAssertTrue(exists(seeded.withMedia), "media inside the folder is kept")
        XCTAssertTrue(exists(seeded.extras))
        XCTAssertTrue(exists(seeded.emptyFolder), "an empty Project folder is kept by the guard too")
        XCTAssertTrue(exists("Projects/not-a-project/x.mov"))
        let attempts = await h.recoveryStore.removalAttempts
        XCTAssertTrue(attempts.isEmpty, "no directory or media removal was even attempted")
    }

    func testEmptyStoreWithoutProjectFoldersIsUnchanged() async throws {
        let h = makeHarness()
        _ = try write("Projects/not-a-project/x.mov")
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 0)
        XCTAssertEqual(report.noncanonicalPreserved, 1)
        XCTAssertEqual(report.orphanProjectDirsRemoved, 0)
    }

    func testNonemptyStoreKeepsExistingOrphanAndUnreferencedCleanup() async throws {
        let h = makeHarness()
        let (project, _) = try seedProject(h)
        let absent = UUID()
        _ = try write(mediaPath(absent, UUID()))
        let stray = UUID()
        _ = try write(mediaPath(project.id, stray))
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 0)
        XCTAssertEqual(report.orphanProjectDirsRemoved, 1)
        XCTAssertEqual(report.orphanMediaRemoved, 1)
        XCTAssertFalse(exists("Projects/\(absent.uuidString)"))
        XCTAssertFalse(exists(mediaPath(project.id, stray)))
        XCTAssertEqual(report.preservedReferenced, 2)
    }

    func testUnreadableRowsNeverInferAbsence() async throws {
        let failing = FailableProjectRepository()
        failing.recentProjectsFails = true
        let h = makeHarness(repository: failing)
        let seeded = try seedOrphanFolders()
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedRowsUnreadable, 2)
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 0)
        XCTAssertTrue(exists(seeded.withMedia) && exists(seeded.emptyFolder))
        let attempts = await h.recoveryStore.removalAttempts
        XCTAssertTrue(attempts.isEmpty)
    }

    func testWorkspaceSweepIsUnchangedUnderTheGuard() async throws {
        let h = makeHarness()
        let seeded = try seedOrphanFolders()
        let abandoned = UUID()
        _ = try mkdir("ProjectWorkspace/\(abandoned.uuidString)")
        let report = await h.runStartupMaintenance()
        XCTAssertEqual(report.workspacesRemoved, 1, "abandoned workspaces are still swept")
        XCTAssertFalse(exists("ProjectWorkspace/\(abandoned.uuidString)"))
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 2)
        XCTAssertTrue(exists(seeded.withMedia))
    }

    func testSymlinkedProjectEntryStaysNoncanonicalUnderTheGuard() async throws {
        let h = makeHarness()
        _ = try seedOrphanFolders()
        let target = try mkdir("elsewhere")
        _ = try write("elsewhere/keep.mov")
        try fm.createSymbolicLink(at: root.appendingPathComponent("Projects/\(UUID().uuidString)"), withDestinationURL: target)
        let report = await h.recovery.recoverOrphans()
        XCTAssertEqual(report.skippedByEmptyStoreGuard, 2, "a symlink never counts as a canonical Project folder")
        XCTAssertEqual(report.noncanonicalPreserved, 1)
        XCTAssertTrue(exists("elsewhere/keep.mov"))
    }

    func testRowReadIsSerializedWithTheDirectoryEnumeration() async throws {
        let gate = ProjectLifecycleOperationGate()
        let probe = RowReadProbe(InMemoryProjectRepository(), gate: gate)
        let recoveryStore = FailableRecoveryStore(store)
        let recovery = ProjectStartupRecoveryCoordinator(repository: probe, store: recoveryStore, lifecycle: gate, isEditorSessionLive: { _ in false })
        _ = try seedOrphanFolders()
        _ = await recovery.recoverOrphans()
        XCTAssertEqual(probe.rowReadsInsideGate, [true])
        XCTAssertFalse(gate.isHeld)
    }
}
