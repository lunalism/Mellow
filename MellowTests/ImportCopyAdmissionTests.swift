import Foundation
import XCTest
@testable import Mellow

/// ADR-050 050-C C0 / C0a copy admission on isolated temporary roots with injected capacity readers. No Photos,
/// no picker automation, no real device store.
final class ImportCopyAdmissionTests: XCTestCase {
    private let reserve = ImportStoragePolicy.importSafetyReserveBytes
    private var root: URL!
    private var outside: URL!
    private var readOnly: [URL] = []

    override func setUpWithError() throws {
        root = TestSupport.temporaryRoot("copy-admission")
        outside = TestSupport.temporaryRoot("copy-admission-provider")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
    }

    override func tearDown() {
        for directory in readOnly { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path) }
        try? FileManager.default.removeItem(at: root)
        try? FileManager.default.removeItem(at: outside)
    }

    /// Records every capacity reading and answers from a script (lock-based: the C0a reader is synchronous).
    final class CapacityLog: @unchecked Sendable {
        private let lock = NSLock()
        private var recorded: [URL] = []
        private let answer: Int64?
        init(_ answer: Int64?) { self.answer = answer }
        func read(_ location: URL) -> Int64? { lock.lock(); defer { lock.unlock() }; recorded.append(location); return answer }
        var locations: [URL] { lock.lock(); defer { lock.unlock() }; return recorded }
        var count: Int { locations.count }
    }

    private func file(_ bytes: Int, in directory: URL, name: String = UUID().uuidString) throws -> URL {
        let url = directory.appendingPathComponent(name).appendingPathExtension("mov")
        try Data(repeating: 0x42, count: bytes).write(to: url)
        return url
    }

    private func contents(_ directory: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
    }

    // MARK: - Shared check (source bytes + Import reserve)

    func testEqualityPassesAndOneByteShortFails() {
        XCTAssertTrue(ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: 1_000 + reserve).passes, "equality passes")
        XCTAssertEqual(ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: 999 + reserve),
                       .insufficient(requiredBytes: 1_000 + reserve, usableBytes: 999 + reserve))
        XCTAssertEqual(reserve, 268_435_456, "the accepted Import reserve, not the Phase 5 100 MiB")
    }

    func testUnknownInvalidAndOverflowFailClosed() {
        XCTAssertEqual(ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: nil), .capacityUnknown(requiredBytes: 1_000 + reserve))
        XCTAssertEqual(ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: -1), .capacityUnknown(requiredBytes: 1_000 + reserve))
        XCTAssertFalse(ImportCopyAdmission.check(sourceBytes: nil, usableCapacity: .max).passes, "unknown size")
        XCTAssertFalse(ImportCopyAdmission.check(sourceBytes: -1, usableCapacity: .max).passes, "invalid size")
        XCTAssertEqual(ImportCopyAdmission.check(sourceBytes: .max, usableCapacity: .max), .invalidEstimate(.arithmeticOverflow))
        for check in [ImportStorageCheck.capacityUnknown(requiredBytes: 5), .invalidEstimate(.arithmeticOverflow)] {
            guard case .insufficient = ImportCopyAdmission.verdict(check) else { return XCTFail("\(check) must refuse") }
        }
    }

    func testTransferGateUsesSourceBytesPlusImportReserve() async {
        let gate = ImportTransferCopyGate { 5_000 + self.reserve }
        let pass = await gate.check(additionalBytes: 5_000)
        XCTAssertEqual(pass, .sufficient)
        let short = await gate.check(additionalBytes: 5_001)
        XCTAssertEqual(short, .insufficient(requiredBytes: 5_001 + reserve, usableBytes: 5_000 + reserve))
        let unknown = await ImportTransferCopyGate { nil }.check(additionalBytes: 1)
        XCTAssertEqual(unknown, .insufficient(requiredBytes: 1 + reserve, usableBytes: 0))
        let negative = await gate.check(additionalBytes: -1)
        guard case .insufficient = negative else { return XCTFail("negative input fails closed") }
    }

    func testProductionReadersUseTheRequestedLocation() throws {
        XCTAssertNotNil(ImportCopyAdmission.usableCapacity(forVolumeOf: FileManager.default.temporaryDirectory), "transfer volume is readable")
        XCTAssertNil(ImportCopyAdmission.usableCapacity(forVolumeOf: outside.appendingPathComponent("missing/deeper")), "unreadable = unknown")
        let source = try file(1_234, in: outside)
        XCTAssertEqual(ImportCopyAdmission.sourceByteCount(of: source), 1_234)
        XCTAssertNil(ImportCopyAdmission.sourceByteCount(of: outside.appendingPathComponent("missing.mov")))
    }

    // MARK: - C0 in the shared received-file path

    /// ADR-050 capacity lookup (2026-11-24). A model of a URL-held value: a read returns the value held for that URL
    /// when there is one, and otherwise takes the next "volume" reading and holds it. A reader that skips the
    /// invalidation therefore keeps returning the first reading; Mellow's reader returns each new one. Deterministic:
    /// no live disk reading is compared.
    func testCapacityLookupInvalidatesTheURLValueBeforeEveryRead() {
        final class HeldValues: @unchecked Sendable {
            let lock = NSLock()
            var volume: [Int64?]
            var held: [String: Int64?] = [:]
            var events: [String] = []
            init(_ volume: [Int64?]) { self.volume = volume }
            func invalidate(_ url: URL) { lock.lock(); held[url.path] = nil; events.append("invalidate \(url.lastPathComponent)"); lock.unlock() }
            func read(_ url: URL) -> Int64? {
                lock.lock(); defer { lock.unlock() }
                events.append("read \(url.lastPathComponent)")
                if let value = held[url.path] { return value }
                let value = volume.isEmpty ? nil : volume.removeFirst()
                held[url.path] = .some(value)
                return value
            }
        }
        let location = URL(fileURLWithPath: "/volume/target", isDirectory: true)
        func lookup(_ model: HeldValues) -> ImportCapacityLookup {
            ImportCapacityLookup(invalidate: { model.invalidate($0) }, read: { model.read($0) })
        }

        // The model itself: without invalidation the first reading is reused (this is what the test must catch).
        let reused = HeldValues([100, 200, 300])
        XCTAssertEqual([reused.read(location), reused.read(location), reused.read(location)], [100, 100, 100])

        let model = HeldValues([100, 200, 300])
        let readings = (0..<3).map { _ in ImportCopyAdmission.usableCapacity(forVolumeOf: location, lookup: lookup(model)) }
        XCTAssertEqual(readings, [100, 200, 300], "every lookup takes a new reading")
        XCTAssertEqual(model.events, Array(repeating: ["invalidate target", "read target"], count: 3).flatMap { $0 },
                       "invalidate, then read the same URL — once each per lookup")

        // Unavailable, failed and negative readings stay unknown (admission refuses), also after an earlier good one.
        let failing = HeldValues([500, nil, -1])
        XCTAssertEqual(ImportCopyAdmission.usableCapacity(forVolumeOf: location, lookup: lookup(failing)), 500)
        XCTAssertNil(ImportCopyAdmission.usableCapacity(forVolumeOf: location, lookup: lookup(failing)), "a failed read is not replaced by the earlier value")
        XCTAssertNil(ImportCopyAdmission.usableCapacity(forVolumeOf: location, lookup: lookup(failing)), "negative = unknown")
        guard case .capacityUnknown = ImportCopyAdmission.check(sourceBytes: 1, usableCapacity: nil) else { return XCTFail("unknown capacity must refuse") }
        XCTAssertNotNil(ImportCopyAdmission.refusalReason(ImportCopyAdmission.check(sourceBytes: 1, usableCapacity: nil)))
    }

    /// Both production entry points go through the Foundation lookup and still read the volume: the copy-admission
    /// reader (C0 / C0a) and the store's root reader (C1 / C2 / C3 / CR), repeatedly on the same URL value.
    func testBothProductionCapacityEntryPointsReadThroughTheFoundationLookup() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProjectMediaStore(root: directory)
        for _ in 0..<2 {
            XCTAssertGreaterThan(try XCTUnwrap(ImportCopyAdmission.usableCapacity(forVolumeOf: directory)), 0)
            let root = await store.rootUsableCapacity()
            XCTAssertGreaterThan(try XCTUnwrap(root), 0)
        }
    }

    func testC0ChecksTheExactSourceSizeBeforeCopying() async throws {
        let source = try file(4_321, in: outside)
        let log = CapacityLog(4_321 + reserve)
        let transfer = root.appendingPathComponent("ProjectMediaTransfer", isDirectory: true)
        let copied = try await ReceivedVideoFile.receive(source, into: transfer, gate: ImportTransferCopyGate { log.read(transfer) })
        let reads = log.count
        XCTAssertEqual(reads, 1)
        XCTAssertEqual(try Data(contentsOf: copied).count, 4_321)
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path), "the provider's file is never touched")
    }

    func testC0RefusalCopiesNothingAndPreservesTheSource() async throws {
        let source = try file(4_321, in: outside)
        let transfer = root.appendingPathComponent("ProjectMediaTransfer", isDirectory: true)
        for capacity in [Int64(4_320) + reserve, nil] {
            do {
                _ = try await ReceivedVideoFile.receive(source, into: transfer, gate: ImportTransferCopyGate { capacity })
                XCTFail("must refuse")
            } catch let refusal as ProjectMediaAdmissionRefused {
                XCTAssertEqual(refusal.boundary, .c0TransferCopy)
            }
            XCTAssertTrue(contents(transfer).isEmpty, "no partial or new copy")
            XCTAssertEqual(try Data(contentsOf: source).count, 4_321)
        }
    }

    func testC0UnknownSizeOrMissingGateNeverPasses() async throws {
        let transfer = root.appendingPathComponent("ProjectMediaTransfer", isDirectory: true)
        let log = CapacityLog(.max)
        do {
            _ = try await ReceivedVideoFile.receive(outside.appendingPathComponent("vanished.mov"), into: transfer,
                                                    gate: ImportTransferCopyGate { log.read(transfer) })
            XCTFail("unknown size must refuse")
        } catch let refusal as ProjectMediaAdmissionRefused {
            XCTAssertEqual(refusal.reason, .sourceSizeUnknown)
        }
        let reads = log.count
        XCTAssertEqual(reads, 0, "an unknown size refuses before any capacity read")

        let source = try file(10, in: outside)
        do {
            _ = try await ReceivedVideoFile.receive(source, into: transfer, gate: nil)
            XCTFail("no published gate must never mean a silent pass")
        } catch is ProjectMediaAdmissionRefused {}
        XCTAssertTrue(contents(transfer).isEmpty)
    }

    // MARK: - OC-6 option 2: out-of-space while writing the transfer copy (after C0, before an Accepted Set)

    private func workspaceFiles(_ workspace: ProjectMediaWorkspace) -> [String] { contents(workspace.directory) }

    @MainActor
    func testTransferCopyFailureRemovesThePartialFileAndRecordsItsClassification() async throws {
        let transfer = root.appendingPathComponent("ProjectMediaTransfer", isDirectory: true)
        for (error, expected) in [(TransferCopyTestSelector.outOfSpace, ImportWriteFailureKind.outOfSpace), (TransferCopyTestSelector.unrelated, .other)] {
            let source = try file(4_321, in: outside)
            let slot = TransferCopyFailureSlot()
            var partial: URL?
            do {
                _ = try await ReceivedVideoFile.receive(source, into: transfer, gate: ImportTransferCopyGate { .max }, copyFailure: slot) { _, destination in
                    try Data(repeating: 0x42, count: 1_000).write(to: destination)   // a partial destination exists…
                    partial = destination
                    throw error                                                    // …when the write fails
                }
                XCTFail("the copy failure must be thrown")
            } catch let thrown as NSError {
                XCTAssertEqual(thrown, error, "the original write error is rethrown unchanged")
            }
            XCTAssertNotNil(partial, "the injected copy ran after C0 admitted the file")
            XCTAssertTrue(contents(transfer).isEmpty, "the partial transfer copy is removed")
            XCTAssertEqual(slot.take(), expected, "classified at the copy boundary")
            XCTAssertNil(slot.take(), "reading clears the note")
            XCTAssertEqual(try Data(contentsOf: source).count, 4_321, "the provider's file is never touched")
        }
    }

    @MainActor
    func testConfirmedOutOfSpaceEndsTheSelectionAsStorageShortageHoweverThePickerSurfacesIt() async throws {
        let store = ProjectMediaStore(root: root)
        for surface in [TransferCopyTestSelector.Surface.rethrow, .opaqueError, .nilResult] {
            let source = try file(4_321, in: outside)
            let selector = TransferCopyTestSelector(root: root, steps: [.init(source: source, copy: .failAfterPartial(TransferCopyTestSelector.outOfSpace), surface: surface)])
            let workspace = try await store.beginWorkspace()
            let outcome = await selector.selectVideos(into: workspace, store: store, admission: ImportTransferCopyGate { .max })
            guard case .insufficientStorage = outcome else { return XCTFail("\(surface): \(outcome)") }
            XCTAssertEqual(selector.partialDestinations.count, 1)
            XCTAssertTrue(contents(selector.transferDirectory).isEmpty, "\(surface): partial removed")
            XCTAssertTrue(workspaceFiles(workspace).isEmpty, "\(surface): nothing adopted")
            XCTAssertEqual(try Data(contentsOf: source).count, 4_321)
            await store.discard(workspace)
        }
    }

    @MainActor
    func testOtherCopyErrorsAndUnexplainedNilResultsStayGenericFailures() async throws {
        let store = ProjectMediaStore(root: root)
        // An unrelated write error, however it surfaces, is not a storage shortage.
        for surface in [TransferCopyTestSelector.Surface.rethrow, .opaqueError, .nilResult] {
            let source = try file(100, in: outside)
            let selector = TransferCopyTestSelector(root: root, steps: [.init(source: source, copy: .failAfterPartial(TransferCopyTestSelector.unrelated), surface: surface)])
            let workspace = try await store.beginWorkspace()
            let outcome = await selector.selectVideos(into: workspace, store: store, admission: ImportTransferCopyGate { .max })
            guard case .failed = outcome else { return XCTFail("\(surface): \(outcome)") }
            XCTAssertTrue(contents(selector.transferDirectory).isEmpty)
            await store.discard(workspace)
        }
        // A nil result with no copy failure behind it, and an opaque provider error that merely LOOKS like out-of-space
        // (Mellow's copy never ran), are not evidence of a shortage either.
        for step in [TransferCopyTestSelector.Step(source: try file(100, in: outside), copy: .neverRuns, surface: .nilResult),
                     TransferCopyTestSelector.Step(source: try file(100, in: outside), copy: .neverRuns, surface: .providerError(TransferCopyTestSelector.outOfSpace))] {
            let selector = TransferCopyTestSelector(root: root, steps: [step])
            // A stale note from an earlier transfer must not leak into this item.
            selector.copyFailure.record(.outOfSpace)
            let workspace = try await store.beginWorkspace()
            let outcome = await selector.selectVideos(into: workspace, store: store, admission: ImportTransferCopyGate { .max })
            guard case .failed = outcome else { return XCTFail("\(step.surface): \(outcome)") }
            await store.discard(workspace)
        }
    }

    @MainActor
    func testOutOfSpaceOnALaterItemLeavesEarlierCopiesToTheCallersWorkspaceDiscard() async throws {
        let store = ProjectMediaStore(root: root)
        let first = try file(100, in: outside), second = try file(200, in: outside)
        let selector = TransferCopyTestSelector(root: root, steps: [.init(source: first, copy: .real, surface: .rethrow),
                                                                    .init(source: second, copy: .failAfterPartial(TransferCopyTestSelector.outOfSpace), surface: .nilResult)])
        let workspace = try await store.beginWorkspace()
        let outcome = await selector.selectVideos(into: workspace, store: store, admission: ImportTransferCopyGate { .max })
        guard case .insufficientStorage = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(workspaceFiles(workspace).count, 1, "the first item was adopted and waits for the caller's discard")
        XCTAssertTrue(contents(selector.transferDirectory).isEmpty)
        await store.discard(workspace)
        XCTAssertFalse(FileManager.default.fileExists(atPath: workspace.directory.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path) && FileManager.default.fileExists(atPath: second.path))
    }

    // MARK: - C0a in adoption's copy fallback

    func testSuccessfulRenameNeverReadsCapacity() async throws {
        let log = CapacityLog(0)   // would refuse if it were ever consulted
        let store = ProjectMediaStore(root: root, copyFallbackCapacity: { log.read($0) })
        let workspace = try await store.beginWorkspace()
        let source = try file(2_000, in: FileManager.default.temporaryDirectory)
        let adopted = try await store.adopt(source, into: workspace)
        XCTAssertTrue(FileManager.default.fileExists(atPath: adopted.path))
        let reads = log.count
        XCTAssertEqual(reads, 0, "a rename charges no copy bytes and reads no capacity")
    }

    /// The source's parent is made read-only, so `rename` fails while `copy` still works: the real fallback path.
    private func fallbackSource(_ bytes: Int) throws -> URL {
        let directory = outside.appendingPathComponent("locked-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let source = try file(bytes, in: directory)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
        readOnly.append(directory)
        return source
    }

    func testCopyFallbackRunsC0aOnTheMellowRootVolumeBeforeWriting() async throws {
        let log = CapacityLog(3_000 + reserve)
        let store = ProjectMediaStore(root: root, copyFallbackCapacity: { log.read($0) })
        let workspace = try await store.beginWorkspace()
        let source = try fallbackSource(3_000)
        let adopted = try await store.adopt(source, into: workspace)
        XCTAssertEqual(try Data(contentsOf: adopted).count, 3_000)
        let locations = log.locations
        XCTAssertEqual(locations.map(\.standardizedFileURL.path), [workspace.directory.standardizedFileURL.path],
                       "one reading, of the Mellow-root (workspace) volume only")
    }

    func testC0aRefusalWritesNothingAndPreservesTheSource() async throws {
        for capacity in [Int64(2_999) + reserve, nil] {
            let store = ProjectMediaStore(root: root, copyFallbackCapacity: { _ in capacity })
            let workspace = try await store.beginWorkspace()
            let source = try fallbackSource(3_000)
            do {
                _ = try await store.adopt(source, into: workspace)
                XCTFail("must refuse")
            } catch let refusal as ProjectMediaAdmissionRefused {
                XCTAssertEqual(refusal.boundary, .c0aAdoptionCopyFallback)
                XCTAssertEqual(refusal.reason, capacity == nil ? .capacityUnknown : .insufficient)
            }
            XCTAssertTrue(contents(workspace.directory).isEmpty, "no copy was started")
            XCTAssertEqual(try Data(contentsOf: source).count, 3_000, "the source is preserved")
            await store.discard(workspace)
        }
    }

    // MARK: - Presentation and the unchanged final guard

    @MainActor
    func testAdmissionRefusalUsesR4Section4CopyWhileTheFinalGuardKeepsItsOwn() {
        typealias Entry = ProjectsEntryModel.CompositionMessage
        XCTAssertEqual(Entry.importStorageInsufficient.title, "저장 공간이 부족해요")
        XCTAssertEqual(Entry.importStorageInsufficient.message, "영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.")
        XCTAssertEqual(ProjectEditorMessage.addImportStorageInsufficient.title, "저장 공간이 부족해요")
        XCTAssertEqual(ProjectEditorMessage.addImportStorageInsufficient.message, "영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.")
        // The Phase 5 commit-time final guard: same reserve, same copy as before.
        XCTAssertEqual(ProjectCompositionPolicy.materializationSafetyReserveBytes, 104_857_600)
        XCTAssertEqual(Entry.insufficientStorage.message, "공간을 확보한 뒤 다시 시도해 주세요.")
        XCTAssertEqual(ProjectEditorMessage.addInsufficientStorage.message, "공간을 확보한 뒤 다시 시도해 주세요.")
    }

    // MARK: - DEBUG import storage decision trace (format only; off by default, never changes admission)

    func testDecisionLogIsOffByDefaultAndOnlyWithItsFlag() {
        XCTAssertFalse(ImportStorageDecisionLog.isEnabled(arguments: ["Mellow"]))
        XCTAssertFalse(ImportStorageDecisionLog.isEnabled(arguments: ["Mellow", "-uiTestNormalizerDelay=15000"]))
        XCTAssertTrue(ImportStorageDecisionLog.isEnabled(arguments: ["Mellow", "-debugImportStorageLog"]))
        XCTAssertFalse(ImportStorageDecisionLog.isEnabled, "the test process is not launched with the flag")
    }

    func testC0TraceKeepsTypedPassAndSeparatesWorkFromReserve() {
        let required = 12_006_666 + reserve
        let check = ImportCopyAdmission.check(sourceBytes: 12_006_666, usableCapacity: 40_000_000_000)
        XCTAssertEqual(ImportCopyAdmission.verdict(check), .sufficient, "admission result unchanged")
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: 12_006_666, check: check),
                       "boundary=C0 verdict=sufficient work=12006666 reserve=268435456 required=\(required) usable=40000000000 capacity=read")
    }

    func testC0TraceInsufficientCapacityUnknownAndInvalid() {
        let insufficient = ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: 5)
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: 1_000, check: insufficient),
                       "boundary=C0 verdict=insufficient work=1000 reserve=268435456 required=\(1_000 + reserve) usable=5 capacity=read")
        let unknown = ImportCopyAdmission.check(sourceBytes: 1_000, usableCapacity: nil)
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: 1_000, check: unknown),
                       "boundary=C0 verdict=capacityUnknown work=1000 reserve=268435456 required=\(1_000 + reserve) usable=unknown capacity=unreadable")
        let overflow = ImportCopyAdmission.check(sourceBytes: .max, usableCapacity: 10)
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: .max, check: overflow),
                       "boundary=C0 verdict=invalidEstimate work=\(Int64.max) reserve=unknown required=unknown usable=unknown capacity=unused reason=invalidEstimate")
    }

    func testC0TraceRefusalsBeforeAnyCheckKeepUnknownsAndNeverReadCapacity() {
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: nil, check: nil, refusal: .sourceSizeUnknown),
                       "boundary=C0 verdict=refused work=unknown reserve=unknown required=unknown usable=unknown capacity=notRead reason=sourceSizeUnknown")
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0TransferCopy, sourceBytes: 77, check: nil, refusal: .admissionUnavailable),
                       "boundary=C0 verdict=refused work=77 reserve=unknown required=unknown usable=unknown capacity=notRead reason=admissionUnavailable")
    }

    func testC0aTraceUnknownSourceSize() {
        let check = ImportCopyAdmission.check(sourceBytes: nil, usableCapacity: 1_000_000_000)
        XCTAssertEqual(ImportStorageDecisionLog.copyFields(.c0aAdoptionCopyFallback, sourceBytes: nil, check: check),
                       "boundary=C0a verdict=invalidEstimate work=unknown reserve=unknown required=unknown usable=unknown capacity=unused reason=sourceSizeUnknown")
    }

    func testC0GateStillReadsCapacityExactlyOncePerCheck() async {
        let log = CapacityLog(10_000 + reserve)
        let gate = ImportTransferCopyGate { log.read(self.root) }
        let pass = await gate.check(additionalBytes: 10_000)
        XCTAssertEqual(pass, .sufficient)
        let refuse = await gate.check(additionalBytes: 10_001)
        XCTAssertEqual(refuse, .insufficient(requiredBytes: 10_001 + reserve, usableBytes: 10_000 + reserve))
        XCTAssertEqual(log.count, 2)
    }
}

/// A selection boundary for tests that runs the PRODUCTION transfer sequence (`PhotosVideoSelector.transferOutcome`
/// → `ReceivedVideoFile.receive` → `adopt`) over local provider files, with the write itself and the way the "picker"
/// surfaces the result under the test's control. No Photos access, no picker automation.
@MainActor
final class TransferCopyTestSelector: ProjectMediaSelecting {
    enum Copy {
        case real
        /// Writes a partial destination, then throws.
        case failAfterPartial(NSError)
        /// The provider fails before Mellow's copy is ever attempted.
        case neverRuns
    }
    /// How the picker API reports the item to the selector.
    enum Surface {
        /// The importing closure's error reaches the selector unchanged.
        case rethrow
        /// The picker replaces the error with its own.
        case opaqueError
        /// The picker swallows the error and returns no file.
        case nilResult
        /// The provider itself fails with this error (only meaningful with `.neverRuns`).
        case providerError(NSError)
    }
    struct Step {
        let source: URL
        let copy: Copy
        let surface: Surface

        /// The three cases the model-level tests share.
        enum CopyKind {
            /// Mellow's copy fails with a confirmed out-of-space error that the picker hides behind a nil result.
            case outOfSpace
            /// Mellow's copy fails with an unrelated write error (also hidden behind nil).
            case unrelated
            /// The picker returns nil and Mellow's copy never ran.
            case unexplainedNil

            @MainActor func step(_ source: URL) -> Step {
                switch self {
                case .outOfSpace: return Step(source: source, copy: .failAfterPartial(TransferCopyTestSelector.outOfSpace), surface: .nilResult)
                case .unrelated: return Step(source: source, copy: .failAfterPartial(TransferCopyTestSelector.unrelated), surface: .nilResult)
                case .unexplainedNil: return Step(source: source, copy: .neverRuns, surface: .nilResult)
                }
            }
        }
    }

    static let outOfSpace = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError,
                                    userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))])
    static let unrelated = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                                   userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))])
    private static let opaque = NSError(domain: "TestPickerErrorDomain", code: 1)

    let transferDirectory: URL
    let copyFailure = TransferCopyFailureSlot()
    private let steps: [Step]
    private(set) var selectionCount = 0
    /// Every partial destination an injected failing copy created.
    private(set) var partialDestinations: [URL] = []

    init(root: URL, steps: [Step]) {
        transferDirectory = root.appendingPathComponent("ProjectMediaTransfer-\(UUID().uuidString)", isDirectory: true)
        self.steps = steps
    }

    func selectVideos(into workspace: ProjectMediaWorkspace, store: any ProjectMediaStoring, admission: any ProjectStorageGating) async -> ProjectMediaSelectionOutcome {
        selectionCount += 1
        let directory = transferDirectory, slot = copyFailure
        return await PhotosVideoSelector.transferOutcome(steps, workspace: workspace, store: store, copyFailure: slot) { step in
            if case .neverRuns = step.copy {
                if case .providerError(let error) = step.surface { throw error }
                return nil
            }
            do {
                let url = try await ReceivedVideoFile.receive(step.source, into: directory, gate: admission, copyFailure: slot) { source, destination in
                    switch step.copy {
                    case .real, .neverRuns:
                        try FileManager.default.copyItem(at: source, to: destination)
                    case .failAfterPartial(let error):
                        try Data(repeating: 0x42, count: 64).write(to: destination)
                        self.partialDestinations.append(destination)
                        throw error
                    }
                }
                return ReceivedVideoFile(url: url)
            } catch {
                switch step.surface {
                case .rethrow, .providerError: throw error
                case .opaqueError: throw Self.opaque
                case .nilResult: return nil
                }
            }
        }
    }
}
