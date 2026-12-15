import PhotosUI
import SwiftUI
import XCTest
@testable import Mellow

/// Selection isolation of the real PhotosPicker state bridge, tested directly (no Photos access is
/// available here, so a confirmed item can only ever resolve to `.failed` — which is enough to tell
/// "acted on the selection" apart from "cancelled").
@MainActor
final class PhotosVideoSelectorTests: XCTestCase {
    private var root: URL!
    private var store: ProjectMediaStore!
    private let item = PhotosPickerItem(itemIdentifier: "not-a-real-asset")

    override func setUp() {
        root = TestSupport.temporaryRoot("picker-bridge")
        store = ProjectMediaStore(root: root)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private func begin(_ selector: PhotosVideoSelector) async throws -> (ProjectMediaWorkspace, Task<ProjectMediaSelectionOutcome, Never>) {
        let workspace = try await store.beginWorkspace()
        let task = Task { await selector.selectVideos(into: workspace, store: store, admission: FakeProjectStorageGate(verdict: .sufficient)) }
        await Task.yield()
        for _ in 0..<50 where !selector.isPresented { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(selector.isPresented)
        return (workspace, task)
    }

    /// ADR-040: the selection bound belongs to the session — set for the host before presentation,
    /// cleared when the session resolves, so a later Add session is unlimited again.
    func testSelectionLimitIsPublishedForTheSessionAndClearedOnResolve() async throws {
        let selector = PhotosVideoSelector()
        XCTAssertNil(selector.maxSelectionCount)
        let workspace = try await store.beginWorkspace()
        let task = Task { await selector.selectVideos(into: workspace, store: store, admission: FakeProjectStorageGate(verdict: .sufficient), selectionLimit: 1) }
        await Task.yield()
        for _ in 0..<50 where !selector.isPresented { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(selector.isPresented)
        XCTAssertEqual(selector.maxSelectionCount, 1, "Replace session: exactly one video")
        selector.isPresented = false
        selector.pickerDismissed()
        let outcome = await task.value
        guard case .cancelled = outcome else { return XCTFail("\(outcome)") }
        XCTAssertNil(selector.maxSelectionCount, "cleared with the session")
        let (_, unlimited) = try await begin(selector)
        XCTAssertNil(selector.maxSelectionCount, "an Add session is unlimited")
        selector.isPresented = false
        selector.pickerDismissed()
        _ = await unlimited.value
    }

    /// Numbered selection: multi-select sessions (Select Clips, Editor Add) are `.ordered`; a Replace session bounded
    /// to one video keeps the system single-selection behaviour, and the bound session's behaviour does not outlive it.
    func testMultiSelectSessionsAreOrderedAndReplaceKeepsSingleSelection() async throws {
        XCTAssertEqual(PhotosVideoSelector.selectionBehavior(forLimit: nil), .ordered, "Select Clips / Add: unlimited")
        XCTAssertEqual(PhotosVideoSelector.selectionBehavior(forLimit: 1), .default, "Replace: exactly one video")
        XCTAssertEqual(PhotosVideoSelector.selectionBehavior(forLimit: 3), .ordered, "any multi-video bound stays ordered")

        let selector = PhotosVideoSelector()
        XCTAssertEqual(selector.selectionBehavior, .ordered)
        let workspace = try await store.beginWorkspace()
        let replace = Task { await selector.selectVideos(into: workspace, store: store, admission: FakeProjectStorageGate(verdict: .sufficient), selectionLimit: 1) }
        await Task.yield()
        for _ in 0..<50 where !selector.isPresented { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(selector.isPresented)
        XCTAssertEqual(selector.selectionBehavior, .default, "published for the Replace session before presentation")
        selector.isPresented = false
        selector.pickerDismissed()
        _ = await replace.value
        XCTAssertEqual(selector.selectionBehavior, .ordered, "cleared with the Replace session")

        let (_, add) = try await begin(selector)
        XCTAssertEqual(selector.selectionBehavior, .ordered, "an Add session is ordered")
        selector.isPresented = false
        selector.pickerDismissed()
        _ = await add.value
    }

    /// The confirmed selection is transferred in the order the picker returns it. With `.ordered` that is the user's
    /// final selection order: selecting A, B, C, then deselecting A and selecting it again returns B, C, A.
    func testTransferKeepsTheConfirmedSelectionOrderAfterDeselectionAndReselection() async throws {
        let workspace = try await store.beginWorkspace()
        let incoming = root.appendingPathComponent("incoming", isDirectory: true)
        try FileManager.default.createDirectory(at: incoming, withIntermediateDirectories: true)
        let sizes = ["A": 1, "B": 2, "C": 3]
        let confirmed = ["B", "C", "A"]
        let outcome = await PhotosVideoSelector.transferOutcome(confirmed, workspace: workspace, store: store, copyFailure: TransferCopyFailureSlot()) { name in
            let url = incoming.appendingPathComponent("\(name)-\(UUID().uuidString).mov")
            try Data(repeating: 0x42, count: sizes[name]!).write(to: url)
            return ReceivedVideoFile(url: url)
        }
        guard case .selected(let sources) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(sources.map(\.byteCount), [2, 3, 1], "B, C, A: the reselected video is last")
    }

    func testCancelWithoutSelectionIsCancelledAndSessionStartsEmpty() async throws {
        let selector = PhotosVideoSelector()
        selector.items = [item] // stale write outside any session: ignored
        let (_, task) = try await begin(selector)
        XCTAssertTrue(selector.items.isEmpty, "a session starts with an empty selection")
        selector.isPresented = false
        selector.pickerDismissed()
        let outcome = await task.value
        guard case .cancelled = outcome else { return XCTFail("\(outcome)") }
    }

    func testBindingWriteWhilePickerOpenDoesNotStartTransfer() async throws {
        let selector = PhotosVideoSelector()
        let (_, task) = try await begin(selector)
        selector.items = [item] // e.g. a tap that updates the binding before any confirmation
        try await Task.sleep(for: .seconds(1))
        XCTAssertTrue(selector.isPresented, "still awaiting the picker's dismissal")
        // Only dismissal with the selection still present counts as confirmation.
        selector.isPresented = false
        selector.pickerDismissed()
        let outcome = await task.value
        guard case .failed = outcome else { return XCTFail("acted on the confirmed selection: \(outcome)") }
    }

    func testPriorConfirmedSessionDoesNotLeakIntoCancelledSession() async throws {
        let selector = PhotosVideoSelector()
        // Session 1: confirmed selection (transfer fails here for lack of Photos access).
        let (_, first) = try await begin(selector)
        selector.items = [item]
        selector.isPresented = false
        selector.pickerDismissed()
        guard case .failed = await first.value else { return XCTFail() }
        XCTAssertTrue(selector.items.isEmpty, "selection cleared after a terminal outcome")

        // Session 2: present again, cancel without confirming anything.
        let (_, second) = try await begin(selector)
        XCTAssertTrue(selector.items.isEmpty)
        selector.isPresented = false
        selector.pickerDismissed()
        let outcome = await second.value
        guard case .cancelled = outcome else { return XCTFail("stale selection reused: \(outcome)") }

        // Session 3: cancel → reopen → a new confirmed selection is acted on normally.
        let (_, third) = try await begin(selector)
        selector.items = [item]
        selector.isPresented = false
        selector.pickerDismissed()
        guard case .failed = await third.value else { return XCTFail() }
    }

    func testDoubleDismissalResolvesOnce() async throws {
        let selector = PhotosVideoSelector()
        let (_, task) = try await begin(selector)
        selector.isPresented = false
        selector.pickerDismissed()
        selector.pickerDismissed()
        guard case .cancelled = await task.value else { return XCTFail() }
        XCTAssertFalse(selector.isPresented)
    }

    // MARK: - Route removal at the picker stage (Phase 6 Editor, 2026-10-06)

    func testCancelPendingSelectionResolvesAnOpenSessionAsCancelled() async throws {
        let selector = PhotosVideoSelector()
        let (_, task) = try await begin(selector)
        selector.cancelPendingSelection()   // the host view is gone; no dismissal arrives
        guard case .cancelled = await task.value else { return XCTFail() }
        XCTAssertFalse(selector.isPresented)
        selector.cancelPendingSelection()   // no session: no-op
    }

    func testCancelPendingSelectionNeverInterruptsAStartedTransfer() async throws {
        let selector = PhotosVideoSelector()
        let (_, task) = try await begin(selector)
        selector.items = [item]
        selector.isPresented = false
        selector.pickerDismissed()          // confirmed: the transfer starts synchronously
        selector.cancelPendingSelection()
        let outcome = await task.value
        guard case .failed = outcome else { return XCTFail("the started transfer decides the outcome: \(outcome)") }
    }

    func testEarlyResolvedSessionsDismissalTimerDoesNotCancelTheNextSession() async throws {
        let selector = PhotosVideoSelector()
        let (_, first) = try await begin(selector)
        selector.isPresented = false
        selector.pickerDismissed()          // starts the confirmation-grace timer for THIS session
        selector.cancelPendingSelection()   // ...which is resolved early
        guard case .cancelled = await first.value else { return XCTFail() }
        let (_, second) = try await begin(selector)
        try await Task.sleep(for: PhotosVideoSelector.confirmationGrace + .milliseconds(400))
        XCTAssertTrue(selector.isPresented, "the earlier session's timer left the new session alone")
        selector.isPresented = false
        selector.pickerDismissed()
        guard case .cancelled = await second.value else { return XCTFail() }
    }
}
