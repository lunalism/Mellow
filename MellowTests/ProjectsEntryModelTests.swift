import SwiftData
import XCTest
@testable import Mellow

@MainActor
final class ProjectsEntryModelTests: XCTestCase {
    private final class Recorder {
        var continued: [UUID] = []
        var newProject: [ProjectsEntryModel.NewProjectIntent] = []
        var committed: [UUID] = []
    }

    private var root: URL!
    private var store: ProjectMediaStore!
    override func setUp() {
        root = TestSupport.temporaryRoot("entry-model")
        store = ProjectMediaStore(root: root)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private func makeModel(
        repository: any ProjectRepository,
        recorder: Recorder,
        selector: FakeProjectMediaSelector? = nil,
        gate: (any ProjectStorageGating)? = nil
    ) -> ProjectsEntryModel {
        let selector = selector ?? FakeProjectMediaSelector(script: .cancel)
        let gate = gate ?? FakeProjectStorageGate(verdict: .sufficient)
        return ProjectsEntryModel(
            composition: ProjectCompositionCoordinator(
                repository: repository,
                mediaStore: store,
                validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()),
                storage: gate,
                lifecycle: ProjectLifecycleOperationGate()
            ),
            mediaStore: store,
            mediaSelector: selector,
            storageGate: gate,
            onContinueEditing: { recorder.continued.append($0) },
            onNewProject: { recorder.newProject.append($0) },
            onProjectCommitted: { recorder.committed.append($0) }
        )
    }

    // MARK: - Explicit Project deletion (ADR-036 Revision 1)

    private struct DeletionHarness {
        let model: ProjectsEntryModel
        let repository: FailableProjectRepository
        let recoveryStore: FailableRecoveryStore
        let gate: ProjectLifecycleOperationGate
        let recorder: Recorder
    }

    private func makeDeletionHarness() -> DeletionHarness {
        let repository = FailableProjectRepository()
        let recorder = Recorder()
        let gate = ProjectLifecycleOperationGate()
        let recoveryStore = FailableRecoveryStore(store)
        let storage = FakeProjectStorageGate(verdict: .sufficient)
        let model = ProjectsEntryModel(
            composition: ProjectCompositionCoordinator(repository: repository, mediaStore: store,
                                                       validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()),
                                                       storage: storage, lifecycle: gate),
            mediaStore: store,
            mediaSelector: FakeProjectMediaSelector(script: .cancel),
            storageGate: storage,
            deletion: ProjectDeletionCoordinator(repository: repository, store: recoveryStore, lifecycle: gate),
            onContinueEditing: { recorder.continued.append($0) },
            onNewProject: { recorder.newProject.append($0) },
            onProjectCommitted: { recorder.committed.append($0) })
        return DeletionHarness(model: model, repository: repository, recoveryStore: recoveryStore, gate: gate, recorder: recorder)
    }

    /// A saved Project with real files under the test media root.
    private func seedSavedProject(_ repository: any ProjectRepository, createdAt: Date = Date(), clips count: Int = 2) throws -> VlogProject {
        let id = UUID()
        var clips: [VlogClip] = []
        for index in 0..<count {
            let clipID = UUID()
            let path = try ProjectMediaStore.committedMediaPath(projectID: id, clipID: clipID)
            let url = root.appendingPathComponent(path.value)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 7, count: 64).write(to: url)
            clips.append(try VlogClip(id: clipID, projectID: id, sourceKind: .imported, mediaRelativePath: path, createdAt: createdAt,
                                      sourceDuration: .seconds(2), trimDuration: .seconds(2), sortOrder: index))
        }
        let project = try VlogProject(id: id, createdAt: createdAt, updatedAt: createdAt, orientation: .portrait9x16, clips: clips)
        try repository.create(project)
        return project
    }

    private func projectDirectoryExists(_ id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent("Projects/\(id.uuidString)").path)
    }

    func testDeletionMenuNeedsASavedProjectAndCancelDeletesNothing() async throws {
        let h = makeDeletionHarness()
        h.model.load()
        XCTAssertFalse(h.model.showsProjectDeletion, "no saved Project → no delete item")
        XCTAssertTrue(h.model.canOpenMoreMenu, "the 더 보기 menu (Support, Privacy Policy) opens without a saved Project")
        h.model.requestProjectDeletion()
        XCTAssertFalse(h.model.isDeletionConfirmationPresented)

        let project = try seedSavedProject(h.repository)
        h.model.load()
        XCTAssertTrue(h.model.showsProjectDeletion)
        XCTAssertTrue(h.model.canDeleteProject)
        h.model.requestProjectDeletion()
        XCTAssertEqual(h.model.pendingDeletionProjectID, project.id, "the confirmation is bound to this Project")
        XCTAssertFalse(h.model.canDeleteProject, "one confirmation at a time")
        h.model.cancelProjectDeletion()
        XCTAssertFalse(h.model.isDeletionConfirmationPresented)
        XCTAssertEqual(try h.repository.project(id: project.id), project)
        XCTAssertTrue(projectDirectoryExists(project.id))
        XCTAssertEqual(h.model.savedProjectID, project.id)
        XCTAssertTrue(h.repository.deletedIDs.isEmpty)
    }

    /// The alert's dismissal clears the pending ID through its binding in the same turn as the `삭제` tap; the
    /// deletion must already have captured the ID by then.
    func testConfirmSurvivesTheAlertDismissalThatFollowsTheTap() async throws {
        let h = makeDeletionHarness()
        let project = try seedSavedProject(h.repository)
        h.model.load()
        h.model.requestProjectDeletion()
        let deletion = h.model.confirmProjectDeletion()
        h.model.cancelProjectDeletion()                // what the alert's `isPresented` binding does on dismissal
        XCTAssertTrue(h.model.isDeletingProject, "locked in the same turn as the tap")
        await deletion?.value
        XCTAssertNil(try h.repository.project(id: project.id))
        XCTAssertNil(h.model.savedProjectID)
    }

    /// App Store 1.0: the Support and Privacy Policy links point at the public pages over HTTPS, and their copy is
    /// localized in every shipped language.
    func testInfoLinksArePublicHTTPSPagesWithLocalizedCopy() {
        XCTAssertEqual(ProjectsEntryModel.InfoLinks.support.absoluteString, "https://lunalism.github.io/Mellow/support/")
        XCTAssertEqual(ProjectsEntryModel.InfoLinks.privacyPolicy.absoluteString, "https://lunalism.github.io/Mellow/privacy/")
        for (key, en, ja) in [("지원 및 문의", "Support", "サポート"), ("개인정보처리방침", "Privacy Policy", "プライバシーポリシー")] {
            XCTAssertEqual(MellowLocalization.string(key, language: "ko"), key)
            XCTAssertEqual(MellowLocalization.string(key, language: "en"), en)
            XCTAssertEqual(MellowLocalization.string(key, language: "ja"), ja)
        }
    }

    func testConfirmationCopyIsTheApprovedCopy() {
        typealias Copy = ProjectsEntryModel.DeletionCopy
        XCTAssertEqual(Copy.action, "프로젝트 삭제")
        XCTAssertEqual(Copy.title, "프로젝트를 삭제할까요?")
        XCTAssertEqual(Copy.message, "이 프로젝트와 Mellow에 저장된 프로젝트 영상이 삭제돼요. 사진 앱의 원본 영상은 그대로예요.")
        XCTAssertEqual(Copy.cancel, "취소")
        XCTAssertEqual(Copy.confirm, "삭제")
    }

    func testConfirmedDeletionRemovesOnlyThatProjectAndReturnsToTheEmptyState() async throws {
        let h = makeDeletionHarness()
        // An older Project row with its own media (the repository is multi-project capable) and a Photos-side file.
        let older = try seedSavedProject(h.repository, createdAt: Date(timeIntervalSince1970: 1_000))
        let current = try seedSavedProject(h.repository, createdAt: Date(timeIntervalSince1970: 2_000))
        let original = root.appendingPathComponent("photos-side-original.mov")
        try Data(repeating: 3, count: 128).write(to: original)
        h.model.load()
        XCTAssertEqual(h.model.savedProjectID, current.id)

        h.model.requestProjectDeletion()
        await h.model.confirmProjectDeletion()?.value
        XCTAssertNil(try h.repository.project(id: current.id))
        XCTAssertFalse(projectDirectoryExists(current.id), "its Mellow-owned media is removed")
        XCTAssertNil(h.model.compositionMessage, "a confirmed deletion shows no alert")
        XCTAssertFalse(h.model.isComposing)
        XCTAssertEqual(try h.repository.project(id: older.id), older, "an unrelated Project row is untouched")
        XCTAssertTrue(projectDirectoryExists(older.id), "unrelated Project media is untouched")
        XCTAssertTrue(FileManager.default.fileExists(atPath: original.path))
        // ADR-033 Clarification (2026-11-24): the empty state, although an older row still exists.
        XCTAssertNil(h.model.savedProjectID)
        XCTAssertFalse(h.model.hasSavedProject)
        XCTAssertFalse(h.model.showsProjectDeletion, "no delete menu in the empty state")
        XCTAssertTrue(h.model.canStartNewProject)
        h.model.continueEditing()
        XCTAssertTrue(h.recorder.continued.isEmpty, "loading delivers nothing")
        h.model.requestProjectDeletion()
        XCTAssertFalse(h.model.isDeletionConfirmationPresented, "nothing to delete")
        let markers = await store.pendingProjectDeletions()
        XCTAssertTrue(markers.isEmpty)
    }

    /// ADR-033 Clarification (2026-11-24) on a disposable persistent store left by earlier builds: an older Project A
    /// next to the current Project B. Deleting B returns Projects to the empty state — immediately and after a
    /// relaunch on the same store — while A's row and media survive startup recovery; a newly committed C becomes
    /// loadable; deleting C returns to the empty state again.
    func testDeletingTheCurrentProjectReturnsToTheEmptyStateAndStaysThereAcrossRelaunch() async throws {
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("entry-delete-\(UUID().uuidString).store")
        defer {
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: storeURL.appendingPathExtension("load-eligibility.json"))
        }
        func makeModel(_ repository: SwiftDataProjectRepository, _ recorder: Recorder, _ gate: ProjectLifecycleOperationGate) -> ProjectsEntryModel {
            let storage = FakeProjectStorageGate(verdict: .sufficient)
            return ProjectsEntryModel(
                composition: ProjectCompositionCoordinator(repository: repository, mediaStore: store,
                                                           validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()),
                                                           storage: storage, lifecycle: gate),
                mediaStore: store, mediaSelector: FakeProjectMediaSelector(script: .cancel), storageGate: storage,
                deletion: ProjectDeletionCoordinator(repository: repository, store: store, lifecycle: gate),
                onContinueEditing: { recorder.continued.append($0) },
                onProjectCommitted: { recorder.committed.append($0) })
        }
        /// A "launch": a fresh container, repository and model over the same store, after startup recovery.
        func relaunch() async throws -> (SwiftDataProjectRepository, ProjectsEntryModel, Recorder, ProjectStartupRecoveryReport, ModelContainer) {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
            let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
            let gate = ProjectLifecycleOperationGate()
            let recovery = ProjectStartupRecoveryCoordinator(repository: repository, store: store, lifecycle: gate, isEditorSessionLive: { _ in false })
            let report = await recovery.recoverExplicitlyDeletedProjects() + (await recovery.recoverOrphans())
            let recorder = Recorder()
            let model = makeModel(repository, recorder, gate)
            model.load()
            return (repository, model, recorder, report, container)
        }
        func assertEmptyState(_ model: ProjectsEntryModel, _ recorder: Recorder, _ message: String, line: UInt = #line) {
            XCTAssertNil(model.savedProjectID, message, line: line)
            XCTAssertFalse(model.hasSavedProject, "기존 프로젝트 불러오기 is disabled — \(message)", line: line)
            XCTAssertFalse(model.showsProjectDeletion, "the delete menu is absent — \(message)", line: line)
            XCTAssertTrue(model.canStartNewProject, "새 프로젝트 시작 is available — \(message)", line: line)
            model.continueEditing()
            XCTAssertTrue(recorder.continued.isEmpty, message, line: line)
        }

        // The store as an earlier build left it: older A and current B, no eligibility record. B stays the current
        // Project on upgrade.
        let a: VlogProject, b: VlogProject
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
            let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
            a = try seedSavedProject(repository, createdAt: Date(timeIntervalSince1970: 1_000))
            b = try seedSavedProject(repository, createdAt: Date(timeIntervalSince1970: 2_000))
        }
        do {
            let (repository, model, recorder, _, container) = try await relaunch()
            _ = container
            XCTAssertEqual(model.savedProjectID, b.id, "existing installations keep their current Project")
            model.requestProjectDeletion()
            model.cancelProjectDeletion()
            XCTAssertEqual(model.savedProjectID, b.id, "cancel changes nothing")
            model.requestProjectDeletion()
            await model.confirmProjectDeletion()?.value
            XCTAssertNil(try repository.project(id: b.id))
            XCTAssertFalse(projectDirectoryExists(b.id))
            assertEmptyState(model, recorder, "right after deleting B")
            XCTAssertEqual(try repository.project(id: a.id), a, "A's row and Clips are preserved")
            XCTAssertTrue(projectDirectoryExists(a.id), "A's media is preserved")
            XCTAssertEqual(repository.observeCurrentProjectID(), .none, "the target rechecks use the same rule")
        }
        // Relaunch: still the empty state; startup recovery keeps A as the owner of its media.
        do {
            let (repository, model, recorder, report, container) = try await relaunch()
            _ = container
            assertEmptyState(model, recorder, "after a relaunch")
            XCTAssertEqual(try repository.project(id: a.id), a)
            XCTAssertEqual(try repository.recentProjects().map(\.id), [a.id], "A is still a stored Project")
            XCTAssertTrue(projectDirectoryExists(a.id))
            XCTAssertEqual(report.orphanProjectDirsRemoved + report.orphanMediaRemoved, 0, "A's media is referenced, not orphaned")
            XCTAssertEqual(report.preservedReferenced, a.clips.count)

            // A new Project C is committed: C becomes the loadable Project.
            let c = try seedSavedProject(repository, createdAt: Date(timeIntervalSince1970: 3_000))
            model.load()
            XCTAssertEqual(model.savedProjectID, c.id)
            XCTAssertTrue(model.showsProjectDeletion)
            model.continueEditing()
            XCTAssertEqual(recorder.continued, [c.id], "기존 프로젝트 불러오기 opens C")
            XCTAssertEqual(repository.observeCurrentProjectID(), .project(c.id))

            // Deleting C returns to the empty state again; A is still preserved and still not loadable.
            let recorderAfter = Recorder()
            let modelAfter = makeModel(repository, recorderAfter, ProjectLifecycleOperationGate())
            modelAfter.load()
            modelAfter.requestProjectDeletion()
            await modelAfter.confirmProjectDeletion()?.value
            XCTAssertNil(try repository.project(id: c.id))
            assertEmptyState(modelAfter, recorderAfter, "after deleting C")
            XCTAssertEqual(try repository.project(id: a.id), a)
            XCTAssertTrue(projectDirectoryExists(a.id))
        }
        do {
            let (repository, model, recorder, _, container) = try await relaunch()
            _ = container
            assertEmptyState(model, recorder, "after the second relaunch")
            XCTAssertTrue(projectDirectoryExists(a.id))
            XCTAssertEqual(try repository.recentProjects().map(\.id), [a.id])
        }
    }

    /// The commit boundary (ADR-036 Revision 1 unchanged): a deletion that never commits leaves B loadable; once it
    /// commits, neither a failed media cleanup nor a process that ends before the record is tidied makes A loadable.
    func testEligibilityFollowsTheDeletionCommitBoundary() async throws {
        let storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("entry-boundary-\(UUID().uuidString).store")
        let recordURL = storeURL.appendingPathExtension("load-eligibility.json")
        defer {
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: recordURL)
        }
        let container = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)
        let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
        let a = try seedSavedProject(swiftData, createdAt: Date(timeIntervalSince1970: 1_000))
        let b = try seedSavedProject(swiftData, createdAt: Date(timeIntervalSince1970: 2_000))

        // The deletion never commits: the record was written, the row is still there → B stays loadable.
        let failing = FailableProjectRepository(inner: swiftData)
        failing.deleteFails = true
        let gate = ProjectLifecycleOperationGate()
        let notDeleted = await ProjectDeletionCoordinator(repository: failing, store: store, lifecycle: gate).delete(projectID: b.id)
        XCTAssertEqual(notDeleted, .notDeleted)
        XCTAssertEqual(try swiftData.loadableProjects().map(\.id), [b.id, a.id])
        try JSONEncoder().encode(ProjectLoadEligibility(retired: [], pending: .init(deleted: b.id, retire: [a.id]))).write(to: recordURL)
        XCTAssertEqual(try swiftData.loadableProjects().first?.id, b.id, "a pending record is not in force while B's row exists")
        XCTAssertEqual(swiftData.observeCurrentProjectID(), .project(b.id))

        // The deletion commits but the media cleanup fails: A is not loadable, now or after a relaunch.
        let stuckStore = FailableRecoveryStore(store)
        await stuckStore.setFailing([b.id])
        let deleted = await ProjectDeletionCoordinator(repository: swiftData, store: stuckStore, lifecycle: gate).delete(projectID: b.id)
        XCTAssertEqual(deleted, .deleted(mediaRemoved: false))
        XCTAssertTrue(try swiftData.loadableProjects().isEmpty)
        // …and the process ends before the record is tidied: only the pre-commit record is on disk.
        try JSONEncoder().encode(ProjectLoadEligibility(retired: [], pending: .init(deleted: b.id, retire: [a.id]))).write(to: recordURL)
        let relaunchedContainer = try MellowModelContainer.makePersistentContainer(storeURL: storeURL)   // kept alive for the repository
        let relaunched = SwiftDataProjectRepository(modelContext: relaunchedContainer.mainContext)
        XCTAssertEqual(relaunched.observeCurrentProjectID(), .none)
        XCTAssertTrue(try relaunched.loadableProjects().isEmpty, "the committed deletion retires A even without the tidy-up")
        XCTAssertEqual(try relaunched.project(id: a.id), a)
        XCTAssertEqual(try relaunched.recentProjects().map(\.id), [a.id])

        // An unreadable eligibility record is unknown — never "everything is loadable".
        try Data("not json".utf8).write(to: recordURL)
        XCTAssertThrowsError(try relaunched.loadableProjects())
        XCTAssertEqual(relaunched.observeCurrentProjectID(), .unreadable)
        let recorder = Recorder()
        let storage = FakeProjectStorageGate(verdict: .sufficient)
        let model = ProjectsEntryModel(
            composition: ProjectCompositionCoordinator(repository: relaunched, mediaStore: store,
                                                       validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()),
                                                       storage: storage, lifecycle: gate),
            mediaStore: store, mediaSelector: FakeProjectMediaSelector(script: .cancel), storageGate: storage,
            onContinueEditing: { recorder.continued.append($0) }, onProjectCommitted: { recorder.committed.append($0) })
        model.load()
        XCTAssertTrue(model.isLookupUnknown, "the Projects screen shows the existing unknown state")
        XCTAssertFalse(model.canStartNewProject)
    }

    func testAnOldConfirmationNeverDeletesAReplacement() async throws {
        let h = makeDeletionHarness()
        let a = try seedSavedProject(h.repository, createdAt: Date(timeIntervalSince1970: 1_000))
        h.model.load()
        h.model.requestProjectDeletion()                       // the confirmation is for A
        // A is replaced by B while the confirmation is still pending.
        try h.repository.deleteProject(id: a.id)
        let b = try seedSavedProject(h.repository, createdAt: Date(timeIntervalSince1970: 2_000))
        let deletedBefore = h.repository.deletedIDs
        await h.model.confirmProjectDeletion()?.value
        XCTAssertEqual(h.repository.deletedIDs, deletedBefore, "no delete was issued")
        XCTAssertEqual(try h.repository.project(id: b.id), b)
        XCTAssertTrue(projectDirectoryExists(b.id))
        XCTAssertNil(h.model.compositionMessage)
        XCTAssertEqual(h.model.savedProjectID, b.id)
        // Directly through the coordinator too: a stale ID is refused.
        let outcome = await ProjectDeletionCoordinator(repository: h.repository, store: h.recoveryStore, lifecycle: h.gate).delete(projectID: a.id)
        XCTAssertEqual(outcome, .targetChanged)
    }

    func testDeletionFailuresPreserveTheProjectOrItsMedia() async throws {
        // The delete does not land: the Project and its media stay, and the marker is cleared.
        let failing = makeDeletionHarness()
        let kept = try seedSavedProject(failing.repository)
        failing.repository.deleteFails = true
        failing.model.load()
        failing.model.requestProjectDeletion()
        await failing.model.confirmProjectDeletion()?.value
        XCTAssertEqual(failing.model.compositionMessage, .projectDeletionFailed)
        XCTAssertEqual(try failing.repository.project(id: kept.id), kept)
        XCTAssertTrue(projectDirectoryExists(kept.id))
        XCTAssertEqual(failing.model.savedProjectID, kept.id)
        var markers = await store.pendingProjectDeletions()
        XCTAssertTrue(markers.isEmpty)

        // The delete throws after it landed: absence is confirmed by the fresh read, so it is a deletion.
        let landed = makeDeletionHarness()
        let gone = try seedSavedProject(landed.repository)
        landed.repository.deleteThrowsAfterCommit = true
        landed.model.load()
        landed.model.requestProjectDeletion()
        await landed.model.confirmProjectDeletion()?.value
        XCTAssertNil(landed.model.compositionMessage)
        XCTAssertFalse(projectDirectoryExists(gone.id))
        XCTAssertNil(landed.model.savedProjectID)

        // The result cannot be read: media is preserved and the marker stays for a later launch.
        let uncertain = makeDeletionHarness()
        let unknown = try seedSavedProject(uncertain.repository)
        uncertain.repository.priorObservationOverride = { $0 == unknown.id ? .unreadable : nil }
        uncertain.model.load()
        uncertain.model.requestProjectDeletion()
        await uncertain.model.confirmProjectDeletion()?.value
        XCTAssertEqual(uncertain.model.compositionMessage, .projectInspectionFailed)
        XCTAssertTrue(projectDirectoryExists(unknown.id), "an unverified deletion never removes media")
        markers = await store.pendingProjectDeletions()
        XCTAssertEqual(markers, [unknown.id])
        await store.clearPendingProjectDeletion(projectID: unknown.id)

        // The current saved Project cannot be read before deleting: nothing is attempted.
        let blind = makeDeletionHarness()
        let untouched = try seedSavedProject(blind.repository)
        blind.model.load()
        blind.model.requestProjectDeletion()
        blind.repository.currentProjectOverride = { .unreadable }
        await blind.model.confirmProjectDeletion()?.value
        XCTAssertEqual(blind.model.compositionMessage, .projectInspectionFailed)
        XCTAssertTrue(blind.repository.deletedIDs.isEmpty)
        XCTAssertTrue(projectDirectoryExists(untouched.id))

        // The media removal fails after a confirmed deletion: the deletion stands, the marker keeps it recoverable.
        let stuck = makeDeletionHarness()
        let leftover = try seedSavedProject(stuck.repository)
        await stuck.recoveryStore.setFailing([leftover.id])
        stuck.model.load()
        stuck.model.requestProjectDeletion()
        await stuck.model.confirmProjectDeletion()?.value
        XCTAssertNil(stuck.model.compositionMessage)
        XCTAssertNil(stuck.model.savedProjectID)
        XCTAssertTrue(projectDirectoryExists(leftover.id))
        markers = await store.pendingProjectDeletions()
        XCTAssertEqual(markers, [leftover.id])
    }

    func testDeletionIsLockedWhileAnOperationRunsAndLocksTheScreenWhileItRuns() async throws {
        let h = makeDeletionHarness()
        let project = try seedSavedProject(h.repository)
        h.model.load()
        // Not idle: a Retry decision is pending, or a result alert is on screen.
        h.model.retryPrompt = .preparationFailed
        XCTAssertFalse(h.model.canDeleteProject)
        XCTAssertFalse(h.model.canOpenMoreMenu, "the menu opens only while the screen is idle")
        h.model.requestProjectDeletion()
        XCTAssertFalse(h.model.isDeletionConfirmationPresented)
        h.model.retryPrompt = nil
        h.model.compositionMessage = .preparationFailed
        XCTAssertFalse(h.model.canDeleteProject)
        h.model.compositionMessage = nil
        h.model.requestNewProject()                                   // the replacement confirmation is up
        XCTAssertFalse(h.model.canDeleteProject)
        h.model.cancelReplacement()
        XCTAssertTrue(h.model.canDeleteProject)
        XCTAssertTrue(h.model.canOpenMoreMenu)

        // While the deletion itself waits for and holds the lifecycle gate, the screen is locked.
        h.model.requestProjectDeletion()
        let release = AsyncStream<Void>.makeStream()
        let holder = Task { await h.gate.withExclusiveAccess { for await _ in release.stream { break } } }
        await Task.yield()
        let deletion = h.model.confirmProjectDeletion()
        for _ in 0..<50 where !h.model.isDeletingProject { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(h.model.isDeletingProject)
        XCTAssertTrue(h.model.isComposing, "Back is hidden and both choices are unavailable")
        XCTAssertFalse(h.model.canStartNewProject)
        XCTAssertFalse(h.model.canDeleteProject)
        h.model.continueEditing()
        XCTAssertTrue(h.recorder.continued.isEmpty)
        XCTAssertEqual(try h.repository.project(id: project.id), project, "nothing is deleted before the gate is free")
        release.continuation.yield()
        await holder.value
        await deletion?.value
        XCTAssertFalse(h.model.isComposing)
        XCTAssertNil(h.model.savedProjectID)
        XCTAssertFalse(projectDirectoryExists(project.id))
    }

    private func workspaceCount() -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("ProjectWorkspace").path))?.count ?? 0
    }

    // MARK: - No saved Project

    func testNoSavedProjectReportsNoneAndOnlyNewProjectIntent() async throws {
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()

        XCTAssertNil(model.savedProjectID)
        XCTAssertFalse(model.hasSavedProject)

        // Continue is unavailable: it delivers nothing without a saved Project.
        model.continueEditing()
        XCTAssertTrue(recorder.continued.isEmpty)

        // New project goes straight through without a confirmation; the fake picker cancels.
        model.requestNewProject()
        XCTAssertFalse(model.isReplacementConfirmationPresented)
        XCTAssertEqual(recorder.newProject, [.fresh])
        await Task.yield()
        await model.runSelectClips(.fresh)
        XCTAssertTrue(try repository.recentProjects().isEmpty, "no Project may be created by the entry")
    }

    // MARK: - Saved Project

    func testSavedProjectIsIdentifiedAndContinuePreservesExactID() throws {
        let repository = InMemoryProjectRepository()
        let older = try VlogProject(createdAt: Date(timeIntervalSince1970: 100), updatedAt: Date(timeIntervalSince1970: 100), orientation: .portrait9x16)
        let newer = try VlogProject(createdAt: Date(timeIntervalSince1970: 100), updatedAt: Date(timeIntervalSince1970: 500), orientation: .portrait9x16)
        try repository.create(older)
        try repository.create(newer)
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()

        XCTAssertEqual(model.savedProjectID, newer.id, "coordinator's canonical saved Project")
        XCTAssertTrue(model.hasSavedProject)

        model.continueEditing()
        XCTAssertEqual(recorder.continued, [newer.id], "navigation identity is the exact saved ID")
        XCTAssertTrue(recorder.newProject.isEmpty)
        XCTAssertEqual(Set(try repository.recentProjects().map(\.id)), [older.id, newer.id], "continue deletes nothing")
    }

    func testNewProjectWithSavedProjectEntersReplacementConfirmation() throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()

        model.requestNewProject()
        XCTAssertTrue(model.isReplacementConfirmationPresented)
        XCTAssertTrue(recorder.newProject.isEmpty, "no intent before the user confirms")
        XCTAssertEqual(try repository.recentProjects().map(\.id), [saved.id])
    }

    func testCancelLeavesSavedProjectUntouched() throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()

        model.requestNewProject()
        model.cancelReplacement()
        XCTAssertFalse(model.isReplacementConfirmationPresented)
        XCTAssertTrue(recorder.newProject.isEmpty)
        XCTAssertTrue(recorder.continued.isEmpty)
        XCTAssertEqual(model.savedProjectID, saved.id)
        XCTAssertEqual(try repository.recentProjects().map(\.id), [saved.id])
    }

    func testConfirmEmitsConfirmedIntentWithoutMutatingPersistence() async throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()

        model.requestNewProject()
        model.confirmReplacement()
        XCTAssertFalse(model.isReplacementConfirmationPresented)
        XCTAssertEqual(recorder.newProject, [.replacingSaved(saved.id)])
        await Task.yield()
        await model.runSelectClips(.replacingSaved(saved.id)) // cancelled by the fake selector

        // Confirmation + a cancelled picker never delete, create or mutate anything.
        let all = try repository.recentProjects()
        XCTAssertEqual(all.map(\.id), [saved.id])
        XCTAssertEqual(all.first?.updatedAt, saved.updatedAt)
        XCTAssertEqual(model.savedProjectID, saved.id, "the entry still reports the same saved Project")
    }

    // MARK: - Unsaved Export warning (ADR-061, owner-approved 2026-12-21)

    /// The unsaved results as IDs; `discard` removes only the IDs it is given (like `ExportArtifactStore`).
    final class ExportsProbe {
        var ids: [UUID]
        private(set) var discarded: [Set<UUID>] = []
        init(count: Int) { ids = (0..<count).map { _ in UUID() } }
        var count: Int { ids.count }
        var access: ProjectsEntryModel.UnsavedExports {
            ProjectsEntryModel.UnsavedExports(unresolvedIDs: { self.ids },
                                              discard: { set in self.discarded.append(set); self.ids.removeAll { set.contains($0) } })
        }
    }

    private func makeModel(repository: any ProjectRepository, recorder: Recorder, exports: ExportsProbe,
                           deletion: ProjectDeletionCoordinator? = nil) -> ProjectsEntryModel {
        let gate = FakeProjectStorageGate(verdict: .sufficient)
        return ProjectsEntryModel(
            composition: ProjectCompositionCoordinator(repository: repository, mediaStore: store,
                                                       validator: Phase5ReadyMediaValidator(inspector: AVAssetProjectMediaInspector()),
                                                       storage: gate, lifecycle: ProjectLifecycleOperationGate()),
            mediaStore: store,
            mediaSelector: FakeProjectMediaSelector(script: .cancel),
            storageGate: gate,
            deletion: deletion,
            unsavedExports: exports.access,
            onContinueEditing: { recorder.continued.append($0) },
            onNewProject: { recorder.newProject.append($0) },
            onProjectCommitted: { recorder.committed.append($0) })
    }

    func testReplaceWithAnUnsavedVideoWarnsAndCancelKeepsEverything() async throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder(), exports = ExportsProbe(count: 2)
        let model = makeModel(repository: repository, recorder: recorder, exports: exports)
        model.load()
        model.requestNewProject()
        XCTAssertTrue(model.isReplacementConfirmationPresented)
        let check = model.confirmReplacement()
        XCTAssertTrue(model.isComposing, "locked while checking")
        await check?.value
        XCTAssertEqual(model.unsavedExportWarning, .replace(.replacingSaved(saved.id)))
        XCTAssertTrue(recorder.newProject.isEmpty, "nothing starts before the user decides")
        XCTAssertFalse(model.canDeleteProject)

        // `취소`: the video is kept and the Project is not replaced.
        model.keepUnsavedExport()
        XCTAssertNil(model.unsavedExportWarning)
        XCTAssertTrue(exports.discarded.isEmpty)
        XCTAssertEqual(exports.count, 2)
        XCTAssertTrue(recorder.newProject.isEmpty)
        XCTAssertEqual(try repository.recentProjects().map(\.id), [saved.id])
        XCTAssertEqual(model.savedProjectID, saved.id)
        XCTAssertFalse(model.isComposing)
    }

    /// ADR-061 D1 (b): `버리고 새로 만들기` followed by a cancelled selection keeps the videos; the next replace warns again.
    func testReplaceDiscardThenCancelledSelectionKeepsTheUnsavedVideos() async throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder(), exports = ExportsProbe(count: 1)
        let model = makeModel(repository: repository, recorder: recorder, exports: exports)
        model.load()
        model.requestNewProject()
        await model.confirmReplacement()?.value
        XCTAssertEqual(model.unsavedExportWarning, .replace(.replacingSaved(saved.id)))
        await model.discardUnsavedExportAndContinue()?.value   // the fake selector cancels
        XCTAssertEqual(recorder.newProject, [.replacingSaved(saved.id)], "the confirmed replacement continues to the picker")
        XCTAssertNil(model.unsavedExportWarning)
        XCTAssertTrue(exports.discarded.isEmpty, "nothing is discarded before the replacement is committed")
        XCTAssertEqual(exports.count, 1)
        XCTAssertEqual(model.savedProjectID, saved.id)
        XCTAssertFalse(model.isComposing)

        // Still offered: the next replace asks again.
        model.requestNewProject()
        await model.confirmReplacement()?.value
        XCTAssertEqual(model.unsavedExportWarning, .replace(.replacingSaved(saved.id)))
    }

    func testReplaceWithoutUnsavedVideosDoesNotWarn() async throws {
        let repository = InMemoryProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        let recorder = Recorder(), exports = ExportsProbe(count: 0)
        let model = makeModel(repository: repository, recorder: recorder, exports: exports)
        model.load()
        model.requestNewProject()
        await model.confirmReplacement()?.value
        XCTAssertNil(model.unsavedExportWarning)
        XCTAssertEqual(recorder.newProject, [.replacingSaved(saved.id)])
        XCTAssertTrue(exports.discarded.isEmpty)
    }

    func testDeletionWithAnUnsavedVideoWarnsFirst() async throws {
        let repository = FailableProjectRepository()
        let gate = ProjectLifecycleOperationGate()
        let recorder = Recorder(), exports = ExportsProbe(count: 1)
        let warned = Set(exports.ids)
        let model = makeModel(repository: repository, recorder: recorder, exports: exports,
                              deletion: ProjectDeletionCoordinator(repository: repository, store: FailableRecoveryStore(store), lifecycle: gate))
        let project = try seedSavedProject(repository)
        model.load()
        model.requestProjectDeletion()
        await model.confirmProjectDeletion()?.value
        XCTAssertEqual(model.unsavedExportWarning, .delete(project.id))
        XCTAssertNotNil(try repository.project(id: project.id), "nothing deleted yet")

        model.keepUnsavedExport()
        XCTAssertNotNil(try repository.project(id: project.id), "취소 keeps the Project and the video")
        XCTAssertTrue(exports.discarded.isEmpty)

        model.requestProjectDeletion()
        await model.confirmProjectDeletion()?.value
        await model.discardUnsavedExportAndContinue()?.value
        XCTAssertEqual(exports.discarded, [warned], "discarded together with the confirmed deletion")
        XCTAssertEqual(exports.count, 0)
        XCTAssertNil(try repository.project(id: project.id))
        XCTAssertNil(model.savedProjectID)
    }

    /// ADR-061 D1: a deletion that did not happen keeps the unsaved videos.
    func testFailedDeletionKeepsTheUnsavedVideos() async throws {
        let repository = FailableProjectRepository()
        let gate = ProjectLifecycleOperationGate()
        let recorder = Recorder(), exports = ExportsProbe(count: 1)
        let model = makeModel(repository: repository, recorder: recorder, exports: exports,
                              deletion: ProjectDeletionCoordinator(repository: repository, store: FailableRecoveryStore(store), lifecycle: gate))
        let project = try seedSavedProject(repository)
        model.load()
        repository.deleteFails = true
        model.requestProjectDeletion()
        await model.confirmProjectDeletion()?.value
        XCTAssertEqual(model.unsavedExportWarning, .delete(project.id))
        await model.discardUnsavedExportAndContinue()?.value
        XCTAssertEqual(model.compositionMessage, .projectDeletionFailed)
        XCTAssertNotNil(try repository.project(id: project.id))
        XCTAssertTrue(exports.discarded.isEmpty, "the deletion failed, so nothing is discarded")
        XCTAssertEqual(exports.count, 1)
        XCTAssertFalse(model.isComposing)
    }

    func testLoadFailureIsUnknownAndBlocksCreatingAndOpening() throws {
        let repository = FailingLookupRepository()
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()
        XCTAssertEqual(model.lookup, .unknown, "a failed lookup is unknown, not 'no saved Project' (D8.5a P5)")
        XCTAssertTrue(model.isLookupUnknown)
        XCTAssertNil(model.savedProjectID)
        XCTAssertFalse(model.canStartNewProject)
        model.requestNewProject()
        model.continueEditing()
        XCTAssertFalse(model.isReplacementConfirmationPresented)
        XCTAssertTrue(recorder.newProject.isEmpty, "creation is disabled while unknown")
        XCTAssertTrue(recorder.continued.isEmpty, "opening is disabled while unknown")
        XCTAssertEqual(repository.created, 0, "a failed lookup never creates a Project")
    }

    func testActionsStayDisabledUntilTheFirstSuccessfulLookup() {
        let recorder = Recorder()
        let model = makeModel(repository: InMemoryProjectRepository(), recorder: recorder)
        XCTAssertEqual(model.lookup, .notLoaded)
        XCTAssertFalse(model.canStartNewProject)
        model.requestNewProject()
        XCTAssertTrue(recorder.newProject.isEmpty)
    }

    func testExplicitReloadRestoresActionsOnlyAfterASuccessfulLoad() throws {
        let repository = FailableProjectRepository()
        let saved = try VlogProject(orientation: .portrait9x16)
        try repository.create(saved)
        repository.recentProjectsFails = true
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder)
        model.load()
        XCTAssertEqual(model.lookup, .unknown)

        model.reload()
        XCTAssertEqual(model.lookup, .unknown, "a failed reload stays unknown")
        XCTAssertFalse(model.canStartNewProject)

        repository.recentProjectsFails = false
        model.reload()
        XCTAssertEqual(model.lookup, .loaded(saved.id))
        XCTAssertTrue(model.canStartNewProject)
        model.continueEditing()
        XCTAssertEqual(recorder.continued, [saved.id])

        // A later failure (after a success) is unknown again — never "no saved Project".
        repository.recentProjectsFails = true
        model.load()
        XCTAssertEqual(model.lookup, .unknown)
        XCTAssertFalse(model.hasSavedProject)
    }

    func testSuccessfulEmptyLookupAllowsCreation() {
        let recorder = Recorder()
        let model = makeModel(repository: InMemoryProjectRepository(), recorder: recorder)
        model.load()
        XCTAssertEqual(model.lookup, .loaded(nil))
        XCTAssertFalse(model.isLookupUnknown)
        XCTAssertTrue(model.canStartNewProject)
    }

    func testUnknownLookupContentUsesTheApprovedCopy() {
        let content = ProjectsEntryContent.unknownLookup
        XCTAssertEqual(content.headline, "프로젝트를 불러오지 못했어요")
        XCTAssertEqual(content.supporting, "저장된 프로젝트를 확인할 수 없어요. 다시 불러와주세요.")
        XCTAssertEqual(content.visual, .placeholder)
        XCTAssertEqual(ProjectsEntryModel.UnknownLookupCopy.reloadAction, "다시 불러오기")
    }

    // MARK: - Select Clips flow

    func testPickerCancelIsSilentAndCleansWorkspace() async throws {
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .cancel))
        model.load()
        await model.runSelectClips(.fresh)
        XCTAssertNil(model.compositionMessage, "cancel is not an error")
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertEqual(workspaceCount(), 0, "no leftover operation workspace")
        XCTAssertFalse(model.isComposing)
    }

    func testReadyMediaCommitsAndDeliversProjectID() async throws {
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .fixtures([fixture])))
        model.load()
        await model.runSelectClips(.fresh)
        XCTAssertNil(model.compositionMessage)
        XCTAssertEqual(recorder.committed.count, 1)
        XCTAssertEqual(try repository.recentProjects().map(\.id), recorder.committed)
        XCTAssertEqual(model.savedProjectID, recorder.committed.first, "entry state refreshed after commit")
        XCTAssertEqual(workspaceCount(), 0)
    }

    func testRequiresPreparationShowsMessageAndCreatesNothing() async throws {
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 7)
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .fixtures([fixture])))
        model.load()
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .requiresImportPreparation(.tooLong))
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertEqual(workspaceCount(), 0)
        // Dismiss and retry is possible: the model is idle again.
        model.compositionMessage = nil
        XCTAssertFalse(model.isComposing)
    }

    func testSelectionFailureShowsRecoverableMessage() async throws {
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .fail))
        model.load()
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .preparationFailed)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertEqual(workspaceCount(), 0)
    }

    // MARK: - Reason-specific preparation copy (presentation only)

    func testPreparationReasonsMapToUserFacingCopyWithoutImplementationTerms() {
        typealias Message = ProjectsEntryModel.CompositionMessage
        XCTAssertEqual(Message.requiresImportPreparation(.tooLong).title, "영상이 너무 길어요")
        XCTAssertEqual(Message.requiresImportPreparation(.tooLong).message, "5초 이하의 영상을 선택해주세요.")
        // The Editor's Add Clips shares the exact same copy through the canonical mapping.
        XCTAssertEqual(ProjectEditorMessage.addRequiresImportPreparation(.tooLong).title, "영상이 너무 길어요")
        XCTAssertEqual(ProjectEditorMessage.addRequiresImportPreparation(.tooLong).message, "5초 이하의 영상을 선택해주세요.")
        XCTAssertEqual(ProjectEditorMessage.addRequiresImportPreparation(.orientation).message, Message.requiresImportPreparation(.orientation).message)
        XCTAssertEqual(ProjectEditorMessage.addInvalidMedia.title, Message.invalidMedia.title)
        XCTAssertEqual(ProjectEditorMessage.addInsufficientStorage.message, Message.insufficientStorage.message)
        XCTAssertEqual(Message.requiresImportPreparation(.orientation).title, "세로 영상을 선택해주세요")
        XCTAssertEqual(Message.requiresImportPreparation(.orientation).message, "현재 프로젝트에서는 세로 영상을 바로 사용할 수 있어요.")
        for reason in [Phase5ReadyVerdict.PreparationReason.highDynamicRange, .resolution, .frameRate] {
            XCTAssertEqual(Message.requiresImportPreparation(reason).title, "이 영상은 바로 사용할 수 없어요", "\(reason)")
            XCTAssertEqual(Message.requiresImportPreparation(reason).message, "다른 영상을 선택해주세요.", "\(reason)")
        }
        let all: [Message] = [.requiresImportPreparation(.tooLong), .requiresImportPreparation(.orientation), .requiresImportPreparation(.highDynamicRange), .requiresImportPreparation(.resolution), .requiresImportPreparation(.frameRate), .invalidMedia, .insufficientStorage, .projectInspectionFailed, .replacementTargetInvalidated, .preparationFailed, .saveUnverified, .saveIndeterminate, .notSaved]
        for message in all {
            for banned in ["Phase", "가져오기 단계", "HDR", "transcod", "프레임", "normaliz", "정규화"] {
                XCTAssertFalse((message.title + message.message).localizedCaseInsensitiveContains(banned), "\(message) exposes '\(banned)'")
            }
        }
    }

    func testSelectClipsOutcomeCopyIsExact() {
        typealias Message = ProjectsEntryModel.CompositionMessage
        let expected: [(Message, String, String)] = [
            (.projectInspectionFailed, "프로젝트를 확인하지 못했어요", "프로젝트 화면에서 다시 확인해주세요."),
            (.replacementTargetInvalidated, "프로젝트를 교체하지 못했어요", "교체하려던 프로젝트를 찾을 수 없어요."),
            (.preparationFailed, "영상을 준비하지 못했어요", "영상을 다시 선택해주세요."),
            (.saveUnverified, "저장 확인이 필요해요", "새 프로젝트는 저장되었지만 지금은 확인하지 못했어요. 프로젝트 화면에서 다시 확인해주세요."),
            (.saveIndeterminate, "저장 결과를 확인하지 못했어요", "새 프로젝트가 만들어졌는지 지금은 알 수 없어요. 다시 만들기 전에 프로젝트 화면에서 확인해주세요."),
            (.notSaved, "프로젝트를 만들지 못했어요", "새 프로젝트가 저장되지 않았어요."),
        ]
        for (message, title, body) in expected {
            XCTAssertEqual(message.title, title, "\(message)")
            XCTAssertEqual(message.message, body, "\(message)")
            XCTAssertFalse(body.contains("다시 시도"), "no Retry wording (D8.5a P6)")
        }
    }

    // MARK: - Save outcomes → presentation and refresh (ADR-050 050-D D8.5a)

    private func composeModel(_ repository: FailableProjectRepository, _ recorder: Recorder) async throws -> ProjectsEntryModel {
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .fixtures([fixture])))
        model.load()
        return model
    }

    func testCompletedAfterAThrownSaveNavigatesWithoutAnAlert() async throws {
        let repository = FailableProjectRepository()
        repository.createThrowsAfterCommit = true
        let recorder = Recorder()
        let model = try await composeModel(repository, recorder)
        await model.runSelectClips(.fresh)
        XCTAssertNil(model.compositionMessage, "P4: logged only, no failure alert")
        XCTAssertEqual(recorder.committed.count, 1)
        XCTAssertEqual(model.lookup, .loaded(recorder.committed.first))
    }

    func testNonCompletedOutcomesShowTheirCopyStayAndRefresh() async throws {
        // priorConfirmed (P6)
        var repository = FailableProjectRepository()
        var recorder = Recorder()
        var model = try await composeModel(repository, recorder)
        repository.createFails = true
        repository.onSave = { [unowned repository] in repository.recentProjectsFails = true }
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .notSaved)
        XCTAssertEqual(model.lookup, .unknown, "the lookup ran again after the outcome and its failure is unknown")
        XCTAssertTrue(recorder.committed.isEmpty, "stays on Projects")

        // committedUnverified (U1): the save returned, the observation could not read B.
        repository = FailableProjectRepository()
        recorder = Recorder()
        model = try await composeModel(repository, recorder)
        repository.stateObservationOverride = { expectation, observed in
            PersistedStateObservation(projects: observed.projects.mapValues { _ in .unreadable }, createdIdentityHolders: observed.createdIdentityHolders)
        }
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .saveUnverified)
        XCTAssertTrue(recorder.committed.isEmpty)
        let saved = try XCTUnwrap(try repository.recentProjects().first, "the saved row is never rolled back")
        XCTAssertEqual(model.lookup, .loaded(saved.id), "refreshed after a non-completed outcome")

        // indeterminate (U2): the save threw and the observation is unreadable.
        repository = FailableProjectRepository()
        recorder = Recorder()
        model = try await composeModel(repository, recorder)
        repository.createFails = true
        repository.stateObservationOverride = { _, observed in
            PersistedStateObservation(projects: observed.projects.mapValues { _ in .unreadable }, createdIdentityHolders: nil)
        }
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .saveIndeterminate)
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertEqual(model.lookup, .loaded(nil))
    }

    func testInspectionFailureStaysAndRefreshesTheLookup() async throws {
        let repository = FailableProjectRepository()
        let recorder = Recorder()
        let model = try await composeModel(repository, recorder)
        repository.priorObservationOverride = { [unowned repository] _ in
            repository.recentProjectsFails = true
            return .unreadable
        }
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .projectInspectionFailed)
        XCTAssertEqual(model.lookup, .unknown, "refreshed; the failed refresh stays unknown (no inferred absence)")
        XCTAssertEqual(repository.createCount, 0)
        XCTAssertTrue(TestSupport.noProjectMedia(under: root), "nothing materialized")
    }

    func testInvalidatedReplacementTargetStaysWithoutCreatingB() async throws {
        let repository = FailableProjectRepository()
        let a = try VlogProject(orientation: .portrait9x16)
        try repository.create(a)
        let recorder = Recorder()
        let model = try await composeModel(repository, recorder)
        XCTAssertEqual(model.savedProjectID, a.id)
        try repository.inner.deleteProject(id: a.id)
        await model.runSelectClips(.replacingSaved(a.id))
        XCTAssertEqual(model.compositionMessage, .replacementTargetInvalidated)
        XCTAssertEqual(model.lookup, .loaded(nil), "refreshed exactly once after invalidation (D8.5b)")
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertEqual(repository.createCount, 1, "only the seed: B is never created alone")
        XCTAssertEqual(repository.replaceCount, 0)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertTrue(TestSupport.noProjectMedia(under: root))
    }

    func testInvalidationRefreshesOnceAndAFailedRefreshIsUnknownWithoutRetry() async throws {
        let repository = FailableProjectRepository()
        let a = try VlogProject(orientation: .portrait9x16)
        try repository.create(a)
        let recorder = Recorder()
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let selector = FakeProjectMediaSelector(script: .fixtures([fixture]))
        let model = makeModel(repository: repository, recorder: recorder, selector: selector)
        model.load()
        XCTAssertEqual(model.lookup, .loaded(a.id))
        // A newer Project takes over (A is no longer current) and the post-outcome refresh fails.
        let newer = try VlogProject(createdAt: Date(timeIntervalSinceNow: 60), updatedAt: Date(timeIntervalSinceNow: 60), orientation: .portrait9x16)
        try repository.inner.create(newer)
        repository.recentProjectsFails = true

        await model.runSelectClips(.replacingSaved(a.id))
        XCTAssertEqual(model.compositionMessage, .replacementTargetInvalidated)
        XCTAssertEqual(model.lookup, .unknown, "the one refresh failed: unknown, never inferred absence")
        XCTAssertFalse(model.canStartNewProject)
        XCTAssertEqual(selector.selectionCount, 1, "no automatic composition retry")
        XCTAssertEqual(repository.currentProjectObservations, 1, "one gated composition attempt")
        XCTAssertEqual(repository.replaceCount, 0)
        XCTAssertEqual(repository.createCount, 1, "only the seed: no B-only fallback")
        XCTAssertTrue(recorder.committed.isEmpty)

        // The explicit reload is the only way back.
        repository.recentProjectsFails = false
        model.reload()
        XCTAssertEqual(model.lookup, .loaded(newer.id))
        XCTAssertEqual(selector.selectionCount, 1)
    }

    // MARK: - Pre-copy storage admission (STEP 6B)

    private func fileSize(_ url: URL) throws -> Int64 { Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }

    func testSingleFilePreCopyAdmissionPassesAtBoundaryAndRefusesBelow() async throws {
        let reserve = ProjectCompositionPolicy.materializationSafetyReserveBytes
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let size = try fileSize(fixture)
        XCTAssertGreaterThan(size, 0)

        // available < incoming + reserve → refused before any Mellow-owned copy.
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let selector = FakeProjectMediaSelector(script: .fixtures([fixture]))
        let gate = ScriptedCapacityGate(capacities: [size + reserve - 1])
        let model = makeModel(repository: repository, recorder: recorder, selector: selector, gate: gate)
        await model.runSelectClips(.fresh)
        XCTAssertEqual(model.compositionMessage, .importStorageInsufficient, "selection-time C0 refusal uses R4 §4")
        XCTAssertEqual(selector.admittedBytes, [size])
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertEqual(workspaceCount(), 0, "no copy landed in a workspace")
        XCTAssertTrue(TestSupport.noProjectMedia(under: root), "nothing was materialized")

        // available == incoming + reserve → pass (later checks keep answering the last value).
        let passRecorder = Recorder()
        let passGate = ScriptedCapacityGate(capacities: [size + reserve])
        let passing = makeModel(repository: InMemoryProjectRepository(), recorder: passRecorder, selector: FakeProjectMediaSelector(script: .fixtures([fixture])), gate: passGate)
        await passing.runSelectClips(.fresh)
        XCTAssertEqual(passRecorder.committed.count, 1)
        XCTAssertEqual(passGate.checks.first, size, "admission asked for exactly the incoming byte size")
    }

    func testMultiFileAdmissionIsSequentialAndFailureCleansEarlierCopies() async throws {
        let reserve = ProjectCompositionPolicy.materializationSafetyReserveBytes
        let first = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let second = try await TestMediaFixtures.shared.portrait(seconds: 3)
        let s1 = try fileSize(first), s2 = try fileSize(second)
        // Capacity is queried before each copy: the first passes, the second (after s1 is on disk)
        // reports one byte short of s2 + reserve and must refuse.
        let gate = ScriptedCapacityGate(capacities: [s1 + reserve, s2 + reserve - 1])
        let repository = InMemoryProjectRepository()
        let recorder = Recorder()
        let selector = FakeProjectMediaSelector(script: .fixtures([first, second]))
        let model = makeModel(repository: repository, recorder: recorder, selector: selector, gate: gate)
        await model.runSelectClips(.fresh)

        XCTAssertEqual(gate.checks, [s1, s2], "each check carries only that file's incoming size — the copied first file is never re-counted")
        XCTAssertEqual(model.compositionMessage, .importStorageInsufficient, "selection-time C0 refusal uses R4 §4")
        XCTAssertTrue(recorder.committed.isEmpty, "no partial Project B")
        XCTAssertTrue(try repository.recentProjects().isEmpty)
        XCTAssertEqual(workspaceCount(), 0, "the first file's disposable copy was cleaned with the operation")
        XCTAssertTrue(TestSupport.exists(first) && TestSupport.exists(second), "sources untouched")
    }

    func testMultiFileAdmissionAllPassThenFinalReserveGuardRunsWithZeroAdditional() async throws {
        let reserve = ProjectCompositionPolicy.materializationSafetyReserveBytes
        let first = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let second = try await TestMediaFixtures.shared.portrait(seconds: 3)
        let s1 = try fileSize(first), s2 = try fileSize(second)
        let gate = ScriptedCapacityGate(capacities: [s1 + reserve, s2 + reserve, reserve])
        let recorder = Recorder()
        let model = makeModel(repository: InMemoryProjectRepository(), recorder: recorder, selector: FakeProjectMediaSelector(script: .fixtures([first, second])), gate: gate)
        await model.runSelectClips(.fresh)
        XCTAssertEqual(recorder.committed.count, 1)
        XCTAssertEqual(gate.checks, [s1, s2, 0], "two pre-copy admissions, then the final reserve-only guard (no 2× estimate)")
    }

    func testReplacementPreCopyRefusalLeavesAIntact() async throws {
        let reserve = ProjectCompositionPolicy.materializationSafetyReserveBytes
        let repository = InMemoryProjectRepository()
        let a = try VlogProject(orientation: .portrait9x16)
        try repository.create(a)
        let fixture = try await TestMediaFixtures.shared.portrait(seconds: 2)
        let size = try fileSize(fixture)
        let recorder = Recorder()
        let model = makeModel(repository: repository, recorder: recorder, selector: FakeProjectMediaSelector(script: .fixtures([fixture])), gate: ScriptedCapacityGate(capacities: [size + reserve - 1]))
        model.load()
        await model.runSelectClips(.replacingSaved(a.id))
        XCTAssertEqual(model.compositionMessage, .importStorageInsufficient, "selection-time C0 refusal uses R4 §4")
        XCTAssertEqual(try repository.recentProjects().map(\.id), [a.id], "A intact")
        XCTAssertEqual(model.savedProjectID, a.id)
        XCTAssertTrue(recorder.committed.isEmpty)
        XCTAssertEqual(workspaceCount(), 0)
    }

    /// Repository whose recency lookup fails; everything else is a no-op that counts creations.
    private final class FailingLookupRepository: ProjectRepository {
        private(set) var created = 0
        private enum LookupError: Error { case failed }
        func create(_ project: VlogProject) throws { created += 1 }
        func project(id: UUID) throws -> VlogProject? { nil }
        func recentProjects() throws -> [VlogProject] { throw LookupError.failed }
        func update(_ project: VlogProject) throws {}
        func finalizeDeletedClip(projectID: UUID, clipID: UUID) throws {}
        func deleteProject(id: UUID) throws {}
        func replaceProject(previousID: UUID, with project: VlogProject) throws {}
    }
}
