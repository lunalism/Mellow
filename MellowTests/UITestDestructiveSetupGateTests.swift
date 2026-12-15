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

    // MARK: - Orientation seeds (`-uiTestSeedPortrait` / `-uiTestSeedLandscape`)

    func testOrientationSeedClearsOnlyWhenAllowed() throws {
        let (allowed, saved) = try repositoryWithSavedProjects(count: 2)
        AppEnvironment.seedUITestProjects(arguments: [uiTest, "-uiTestSeedLandscape"], repository: allowed, allowsDestructiveSetup: true)
        let exact = try allowed.recentProjects()
        XCTAssertEqual(exact.map(\.orientation), [.landscape16x9], "the seeded set is exact on the UI-test Simulator")
        XCTAssertTrue(Set(saved).isDisjoint(with: exact.map(\.id)))

        let (device, kept) = try repositoryWithSavedProjects(count: 2)
        AppEnvironment.seedUITestProjects(arguments: ["-uiTestSeedPortrait"], repository: device, allowsDestructiveSetup: false)
        let after = try device.recentProjects().map(\.id)
        XCTAssertEqual(after.count, 3, "create-only: one Project added")
        XCTAssertTrue(Set(kept).isSubset(of: after), "no saved Project deleted")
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
