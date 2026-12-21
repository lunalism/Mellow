import XCTest
@testable import Mellow

/// Destructive UI-test setup (clearing the project store, the synthetic editor seed, the scripted Projects route)
/// may run only in a Simulator build launched with the explicit `-uiTestCamera` UI-test argument. A physical
/// device must keep its saved Projects whatever the launch arguments are.
@MainActor
final class UITestDestructiveSetupGateTests: XCTestCase {
    private let uiTest = "-uiTestCamera"

    // MARK: - The gate

    func testGateAllowsOnlyASimulatorWithTheExplicitUITestArgument() {
        XCTAssertTrue(UITestDestructiveSetupGate.allows(arguments: [uiTest], isSimulator: true))
        XCTAssertFalse(UITestDestructiveSetupGate.allows(arguments: [uiTest], isSimulator: false), "a device is always refused")
        XCTAssertFalse(UITestDestructiveSetupGate.allows(arguments: [], isSimulator: true), "no explicit UI-test launch")
        XCTAssertFalse(UITestDestructiveSetupGate.allows(arguments: ["-uiTestSeedEditorProject", "-uiTestProjectsEntry"], isSimulator: true),
                       "seed or route arguments alone do not open the gate")
        XCTAssertFalse(UITestDestructiveSetupGate.allows(arguments: ["-uiTestCameraX", "uiTestCamera"], isSimulator: true),
                       "only the exact argument counts")
    }

    func testThisTestBuildRunsOnTheSimulator() {
        // The unit suite runs on the Simulator; a device run of this file would read false here.
        #if targetEnvironment(simulator)
        XCTAssertTrue(UITestDestructiveSetupGate.isSimulatorBuild)
        #else
        XCTAssertFalse(UITestDestructiveSetupGate.isSimulatorBuild)
        #endif
    }

    // MARK: - Editor seed (`-uiTestSeedEditorProject`)

    func testRefusedEditorSeedLeavesSavedProjectsAndRouteUntouched() throws {
        let (repository, saved) = try repositoryWithSavedProjects(count: 2)
        let router = AppRouter()
        let arguments = [uiTest, "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestSeedEditorClips=9"]

        let seeded = AppEnvironment.seedEditorProjectAndRouteIfNeeded(
            arguments: arguments, repository: repository, router: router, allowsDestructiveSetup: false)

        XCTAssertNil(seeded, "nothing seeded")
        XCTAssertEqual(Set(try repository.recentProjects().map(\.id)), Set(saved), "no saved Project deleted")
        XCTAssertTrue(router.path.isEmpty, "no Editor route to a seeded Project")
    }

    func testAllowedEditorSeedReplacesTheStoreWithOneSeededProject() throws {
        let (repository, saved) = try repositoryWithSavedProjects(count: 2)
        let router = AppRouter()

        let seeded = AppEnvironment.seedEditorProjectAndRouteIfNeeded(
            arguments: [uiTest, "-uiTestSeedEditorProject", "-uiTestOpenEditor"], repository: repository, router: router,
            allowsDestructiveSetup: true)

        let projects = try repository.recentProjects()
        XCTAssertEqual(projects.count, 1)
        XCTAssertTrue(Set(saved).isDisjoint(with: projects.map(\.id)))
        XCTAssertEqual(seeded, projects.first?.clips.map(\.id))
        XCTAssertEqual(router.path, [.projectEditor(projects[0].id)])
    }

    func testReadOnlyRoutesStayAvailableWhenDestructiveSetupIsRefused() throws {
        // Device preview measurement and reopen checks open the saved Project as it is and change nothing.
        for argument in ["-previewSyncAutoplay=3", "-uiTestReopenEditorProject"] {
            let (repository, saved) = try repositoryWithSavedProjects(count: 1)
            let router = AppRouter()
            _ = AppEnvironment.seedEditorProjectAndRouteIfNeeded(
                arguments: [argument, "-uiTestSeedEditorProject"], repository: repository, router: router, allowsDestructiveSetup: false)
            XCTAssertEqual(try repository.recentProjects().map(\.id), saved, argument)
            XCTAssertEqual(router.path, [.projectEditor(saved[0])], argument)
        }
    }

    // MARK: - Scripted Projects route (`-uiTestProjectsEntry`)

    func testRefusedProjectsRouteKeepsTheStore() throws {
        let (repository, saved) = try repositoryWithSavedProjects(count: 2)
        let proceed = AppEnvironment.prepareUITestProjectsEntryStore(
            arguments: [uiTest, "-uiTestProjectsEntry"], repository: repository, allowsDestructiveSetup: false)
        XCTAssertFalse(proceed, "the route must not be built")
        XCTAssertEqual(Set(try repository.recentProjects().map(\.id)), Set(saved))
    }

    func testAllowedProjectsRouteStartsFromAnEmptyStoreUnlessTheEditorSeedSuppliesIt() throws {
        let (alone, _) = try repositoryWithSavedProjects(count: 2)
        XCTAssertTrue(AppEnvironment.prepareUITestProjectsEntryStore(
            arguments: [uiTest, "-uiTestProjectsEntry"], repository: alone, allowsDestructiveSetup: true))
        XCTAssertTrue(try alone.recentProjects().isEmpty)

        let (withSeed, seeded) = try repositoryWithSavedProjects(count: 1)
        XCTAssertTrue(AppEnvironment.prepareUITestProjectsEntryStore(
            arguments: [uiTest, "-uiTestProjectsEntry", "-uiTestSeedEditorProject"], repository: withSeed, allowsDestructiveSetup: true))
        XCTAssertEqual(try withSeed.recentProjects().map(\.id), seeded, "the editor seed's Project is the saved Project")
    }

    func testAllowedProjectsRouteKeepsTheStoreWhenReopening() throws {
        let (reopened, saved) = try repositoryWithSavedProjects(count: 1)
        XCTAssertTrue(AppEnvironment.prepareUITestProjectsEntryStore(
            arguments: [uiTest, "-uiTestProjectsEntry", "-uiTestReopenProjectsEntry"], repository: reopened, allowsDestructiveSetup: true))
        XCTAssertEqual(try reopened.recentProjects().map(\.id), saved, "the previous launch's Project stays the saved Project")
    }

    // MARK: - Orientation seeds (`-uiTestSeedPortrait` / `-uiTestSeedLandscape`)

    func testAllowedOrientationSeedReplacesTheStoreWithExactlyTheSeededSet() throws {
        let (repository, saved) = try repositoryWithSavedProjects(count: 2)
        AppEnvironment.seedUITestProjects(arguments: [uiTest, "-uiTestSeedLandscape"], repository: repository, allowsDestructiveSetup: true)
        let exact = try repository.recentProjects()
        XCTAssertEqual(exact.map(\.orientation), [.landscape16x9], "the seeded set is exact on the UI-test Simulator")
        XCTAssertTrue(Set(saved).isDisjoint(with: exact.map(\.id)))
    }

    /// Owner decision 2026-12-15: a refused orientation seed creates nothing as well as deleting nothing.
    func testRefusedOrientationSeedCreatesAndDeletesNothing() throws {
        let requests: [[String]] = [
            ["-uiTestSeedPortrait"],                                  // the 2026-10-07 device-batch form
            ["-uiTestSeedLandscape"],
            ["-uiTestSeedPortrait", "-uiTestSeedLandscape"],
            [uiTest, "-uiTestSeedPortrait", "-uiTestSeedLandscape"],   // refused because the build is not the Simulator
        ]
        for arguments in requests {
            let (repository, saved) = try recordingRepository(savedProjects: 2)
            AppEnvironment.seedUITestProjects(arguments: arguments, repository: repository, allowsDestructiveSetup: false)
            XCTAssertEqual(repository.writes, [], "\(arguments)")
            let after = try repository.recentProjects().map(\.id)
            XCTAssertEqual(after.count, saved.count, "\(arguments)")
            XCTAssertEqual(Set(after), Set(saved), "\(arguments)")
        }
    }

    /// Every seed and destructive route requested at once, in an environment the gate refuses: the full startup
    /// sequence performs zero creation and zero deletion and opens no Editor route.
    func testRefusedCombinedSeedRequestsWriteNothing() throws {
        let combined = [
            uiTest, "-uiTestSeedPortrait", "-uiTestSeedLandscape", "-uiTestSeedEditorProject", "-uiTestSeedEditorClips=9",
            "-uiTestSeedEditorDurations600=600,1200", "-uiTestOpenEditor", "-uiTestProjectsEntry",
        ]
        let withoutUITestArgument = Array(combined.dropFirst())
        // A device with the UI-test argument, a Simulator without it, and a device without it.
        for (arguments, isSimulator) in [(combined, false), (withoutUITestArgument, true), (withoutUITestArgument, false)] {
            let allows = UITestDestructiveSetupGate.allows(arguments: arguments, isSimulator: isSimulator)
            XCTAssertFalse(allows, "\(arguments) simulator=\(isSimulator)")
            let (repository, saved) = try recordingRepository(savedProjects: 2)
            let router = AppRouter()
            AppEnvironment.seedUITestProjects(arguments: arguments, repository: repository, allowsDestructiveSetup: allows)
            let seeded = AppEnvironment.seedEditorProjectAndRouteIfNeeded(
                arguments: arguments, repository: repository, router: router, allowsDestructiveSetup: allows)
            let routeBuilt = AppEnvironment.prepareUITestProjectsEntryStore(
                arguments: arguments, repository: repository, allowsDestructiveSetup: allows)
            XCTAssertEqual(repository.writes, [], "zero creation and zero deletion: \(arguments)")
            let after = try repository.recentProjects().map(\.id)
            XCTAssertEqual(after.count, saved.count)
            XCTAssertEqual(Set(after), Set(saved))
            XCTAssertNil(seeded)
            XCTAssertFalse(routeBuilt)
            XCTAssertTrue(router.path.isEmpty)
        }
    }

    func testNoSeedArgumentChangesNothingEvenWhenAllowed() throws {
        let (repository, saved) = try repositoryWithSavedProjects(count: 2)
        let router = AppRouter()
        AppEnvironment.seedUITestProjects(arguments: [uiTest], repository: repository, allowsDestructiveSetup: true)
        XCTAssertNil(AppEnvironment.seedEditorProjectAndRouteIfNeeded(
            arguments: [uiTest, "-uiTestOpenEditor"], repository: repository, router: router, allowsDestructiveSetup: true))
        XCTAssertEqual(Set(try repository.recentProjects().map(\.id)), Set(saved))
        XCTAssertTrue(router.path.isEmpty)
    }

    // MARK: - Helpers

    private func recordingRepository(savedProjects count: Int) throws -> (WriteRecordingProjectRepository, [UUID]) {
        let (inner, ids) = try repositoryWithSavedProjects(count: count)
        return (WriteRecordingProjectRepository(inner: inner), ids)
    }

    private func repositoryWithSavedProjects(count: Int) throws -> (InMemoryProjectRepository, [UUID]) {
        let repository = InMemoryProjectRepository()
        var ids: [UUID] = []
        for _ in 0..<count {
            let project = try VlogProject(orientation: .portrait9x16)
            try repository.create(project)
            ids.append(project.id)
        }
        return (repository, ids)
    }
}

/// Forwards to an inner repository and records every write, so a test can prove that nothing was created, updated
/// or deleted, rather than only that the final project list looks the same.
@MainActor
private final class WriteRecordingProjectRepository: ProjectRepository {
    private let inner: any ProjectRepository
    private(set) var writes: [String] = []
    init(inner: any ProjectRepository) { self.inner = inner }

    func create(_ project: VlogProject) throws { writes.append("create"); try inner.create(project) }
    func update(_ project: VlogProject) throws { writes.append("update"); try inner.update(project) }
    func finalizeDeletedClip(projectID: UUID, clipID: UUID) throws {
        writes.append("finalizeDeletedClip"); try inner.finalizeDeletedClip(projectID: projectID, clipID: clipID)
    }
    func deleteProject(id: UUID) throws { writes.append("deleteProject"); try inner.deleteProject(id: id) }
    func deleteCurrentProject(id: UUID) throws { writes.append("deleteCurrentProject"); try inner.deleteCurrentProject(id: id) }
    func replaceProject(previousID: UUID, with project: VlogProject) throws {
        writes.append("replaceProject"); try inner.replaceProject(previousID: previousID, with: project)
    }

    func project(id: UUID) throws -> VlogProject? { try inner.project(id: id) }
    func recentProjects() throws -> [VlogProject] { try inner.recentProjects() }
    func loadableProjects() throws -> [VlogProject] { try inner.loadableProjects() }
    func observePersistedProject(id: UUID) -> ObservedProjectRecord { inner.observePersistedProject(id: id) }
    func observePersistedState(for expectation: ProjectSaveExpectation) -> PersistedStateObservation {
        inner.observePersistedState(for: expectation)
    }
    func observeCurrentProjectID() -> ObservedCurrentProject { inner.observeCurrentProjectID() }
}
