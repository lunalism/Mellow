import AVFoundation
import XCTest
@testable import Mellow

/// Phase 9 milestone 1: the ADR-060 profile constants, file naming, the storage requirement and the operation
/// workspace / result store with its cleanup and startup sweep.
final class ExportFoundationTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ExportFoundationTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Profile

    func testProfileMatchesADR060() throws {
        XCTAssertEqual(ExportProfile.width, 1080)
        XCTAssertEqual(ExportProfile.height, 1920)
        XCTAssertEqual(ExportProfile.frameDuration, CMTime(value: 1, timescale: 30))
        XCTAssertEqual(ExportProfile.fileType, .mp4)
        XCTAssertTrue(ExportProfile.optimizesForNetworkUse, "fast start is the approved default")
        let video = ExportProfile.videoOutputSettings
        XCTAssertEqual(video[AVVideoCodecKey] as? AVVideoCodecType, .h264)
        let compression = try XCTUnwrap(video[AVVideoCompressionPropertiesKey] as? [String: Any])
        XCTAssertEqual(compression[AVVideoAverageBitRateKey] as? Int, 12_000_000)
        XCTAssertEqual(compression[AVVideoProfileLevelKey] as? String, AVVideoProfileLevelH264HighAutoLevel)
        XCTAssertEqual(compression[AVVideoMaxKeyFrameIntervalDurationKey] as? Double, 1.0)
        XCTAssertEqual(compression[AVVideoMaxKeyFrameIntervalKey] as? Int, 30)
        let color = try XCTUnwrap(video[AVVideoColorPropertiesKey] as? [String: String])
        XCTAssertEqual(color[AVVideoColorPrimariesKey], AVVideoColorPrimaries_ITU_R_709_2)
        XCTAssertEqual(color[AVVideoTransferFunctionKey], AVVideoTransferFunction_ITU_R_709_2)
        XCTAssertEqual(color[AVVideoYCbCrMatrixKey], AVVideoYCbCrMatrix_ITU_R_709_2)
        let audio = ExportProfile.audioOutputSettings
        XCTAssertEqual(audio[AVFormatIDKey] as? AudioFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(audio[AVSampleRateKey] as? Int, 48_000)
        XCTAssertEqual(audio[AVNumberOfChannelsKey] as? Int, 2)
        XCTAssertEqual(audio[AVEncoderBitRateKey] as? Int, 192_000)
        XCTAssertEqual(audio[AVEncoderBitRateStrategyKey] as? String, AVAudioBitRateStrategy_Constant)
    }

    // MARK: File naming

    func testFileNameUsesLocalMinuteWithASCIIDigits() {
        let date = Date(timeIntervalSince1970: 1_798_000_000) // 2026-12-23 04:26:40 UTC
        let seoul = TimeZone(identifier: "Asia/Seoul")!
        XCTAssertEqual(ExportFileNaming.baseName(for: date, timeZone: seoul), "Mellow_20261223_1326")
        XCTAssertEqual(ExportFileNaming.fileName(for: date, taken: [], timeZone: seoul), "Mellow_20261223_1326.mp4")
        XCTAssertEqual(ExportFileNaming.baseName(for: date, timeZone: TimeZone(identifier: "UTC")!), "Mellow_20261223_0426")
    }

    func testFileNameCollisionGetsDeterministicSuffix() {
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        let seoul = TimeZone(identifier: "Asia/Seoul")!
        XCTAssertEqual(ExportFileNaming.fileName(for: date, taken: ["Mellow_20261223_1326.mp4"], timeZone: seoul),
                       "Mellow_20261223_1326_2.mp4")
        XCTAssertEqual(ExportFileNaming.fileName(for: date, taken: ["mellow_20261223_1326.MP4", "Mellow_20261223_1326_2.mp4"], timeZone: seoul),
                       "Mellow_20261223_1326_3.mp4", "case-insensitive, first free index")
        XCTAssertEqual(ExportFileNaming.fileName(for: date, taken: ["Mellow_20261223_1326_2.mp4"], timeZone: seoul),
                       "Mellow_20261223_1326.mp4", "a free base name is used even when a suffixed one exists")
    }

    // MARK: Storage

    func testEstimateAndRequirementFormula() throws {
        // 60 s × 12.192 Mbit/s / 8 × 1.25 = 114,300,000 B + 1 MiB header.
        let estimate = try ExportStorageEstimator.estimatedOutputBytes(durationSeconds: 60)
        XCTAssertEqual(estimate, 114_300_000 + 1_048_576)
        let required = try ExportStorageEstimator.requiredBytes(estimatedOutputBytes: estimate)
        XCTAssertEqual(required, estimate * 2 + 268_435_456)
    }

    func testCheckPassesOnEqualityAndFailsClosed() throws {
        let required = try ExportStorageEstimator.requiredBytes(estimatedOutputBytes: ExportStorageEstimator.estimatedOutputBytes(durationSeconds: 10))
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: 10, usableCapacityBytes: required), .sufficient(requiredBytes: required))
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: 10, usableCapacityBytes: required - 1),
                       .insufficient(requiredBytes: required, usableBytes: required - 1))
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: 10, usableCapacityBytes: nil), .capacityUnknown(requiredBytes: required))
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: 0, usableCapacityBytes: .max), .invalidEstimate)
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: .nan, usableCapacityBytes: .max), .invalidEstimate)
        XCTAssertEqual(ExportStorageEstimator.check(durationSeconds: 1e12, usableCapacityBytes: .max), .invalidEstimate)
        XCTAssertThrowsError(try ExportStorageEstimator.requiredBytes(estimatedOutputBytes: .max / 2 + 1))
    }

    // MARK: Store

    private func store() -> ExportArtifactStore { ExportArtifactStore(root: root) }

    private func finish(_ operation: ExportOperation, sidecar: Bool = true) throws {
        try Data(repeating: 7, count: 1024).write(to: operation.outputURL)
        if sidecar {
            try Data([1, 2, 3]).write(to: operation.directory.appendingPathComponent(operation.outputURL.lastPathComponent + ".sb-1234abcd-Ab12Cd"))
        }
    }

    private func contents(_ url: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []).sorted()
    }

    func testOperationsGetSeparateDirectoriesAndCollisionFreeNames() async throws {
        let store = store()
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        let seoul = TimeZone(identifier: "Asia/Seoul")!
        let first = try await store.beginOperation(now: date, timeZone: seoul)
        try finish(first, sidecar: false)
        let second = try await store.beginOperation(now: date, timeZone: seoul)
        XCTAssertNotEqual(first.directory, second.directory)
        XCTAssertEqual(first.outputURL.lastPathComponent, "Mellow_20261223_1326.mp4")
        XCTAssertEqual(second.outputURL.lastPathComponent, "Mellow_20261223_1326_2.mp4")
        let isLive = await store.liveOperationCount
        XCTAssertEqual(isLive, 2)
    }

    func testDiscardRemovesTheWholeOperationIncludingSidecars() async throws {
        let store = store()
        let operation = try await store.beginOperation()
        try finish(operation)
        await store.discard(operationID: operation.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: operation.directory.path))
        XCTAssertEqual(contents(root), [])
        await store.discard(operationID: operation.id) // idempotent
        let live = await store.liveOperationCount
        XCTAssertEqual(live, 0)
    }

    func testCommitSweepsSidecarsAndWritesManifest() async throws {
        let store = store()
        let operation = try await store.beginOperation()
        try finish(operation)
        let projectID = UUID()
        let artifact = try await store.commit(operation, projectID: projectID, fingerprint: "abc", durationSeconds: 3)
        XCTAssertEqual(contents(operation.directory), [ExportManifest.fileName, operation.outputURL.lastPathComponent].sorted())
        XCTAssertEqual(artifact.manifest.byteCount, 1024)
        XCTAssertEqual(artifact.manifest.photos, .notSaved)
        XCTAssertTrue(artifact.isUnresolved)
        let reloaded = await store.artifact(operationID: operation.id)
        XCTAssertEqual(reloaded?.manifest.fingerprint, "abc")
        XCTAssertEqual(reloaded?.manifest.projectID, projectID)
        let saved = try await store.setPhotos(.saved, operationID: operation.id)
        XCTAssertFalse(saved.isUnresolved)
        let afterSave = await store.artifact(operationID: operation.id)
        XCTAssertEqual(afterSave?.manifest.photos, .saved)
    }

    func testCommitWithoutOutputFails() async throws {
        let store = store()
        let operation = try await store.beginOperation()
        do {
            _ = try await store.commit(operation, projectID: UUID(), fingerprint: "x", durationSeconds: 1)
            XCTFail("expected outputMissing")
        } catch let error as ExportArtifactStoreError {
            XCTAssertEqual(error, .outputMissing)
        }
    }

    func testStartupSweepKeepsUnresolvedAndRemovesIncompleteAndResolved() async throws {
        let seed = store()
        // Interrupted render: output + sidecar, no manifest.
        let interrupted = try await seed.beginOperation()
        try finish(interrupted)
        // Unresolved result (never saved) with a stray sidecar written after commit.
        let unresolved = try await seed.beginOperation()
        try finish(unresolved, sidecar: false)
        _ = try await seed.commit(unresolved, projectID: UUID(), fingerprint: "u", durationSeconds: 1)
        try Data([1]).write(to: unresolved.directory.appendingPathComponent(unresolved.outputURL.lastPathComponent + ".sb-0-0"))
        // Unknown outcome of a Photos save: still unresolved.
        let uncertain = try await seed.beginOperation()
        try finish(uncertain, sidecar: false)
        _ = try await seed.commit(uncertain, projectID: UUID(), fingerprint: "q", durationSeconds: 1)
        _ = try await seed.setPhotos(.saveRequested, operationID: uncertain.id)
        // Resolved: saved to Photos.
        let saved = try await seed.beginOperation()
        try finish(saved, sidecar: false)
        _ = try await seed.commit(saved, projectID: UUID(), fingerprint: "s", durationSeconds: 1)
        _ = try await seed.setPhotos(.saved, operationID: saved.id)
        // Tampered: the file no longer has the recorded size.
        let tampered = try await seed.beginOperation()
        try finish(tampered, sidecar: false)
        _ = try await seed.commit(tampered, projectID: UUID(), fingerprint: "t", durationSeconds: 1)
        try Data([0]).write(to: tampered.outputURL)
        // Something Mellow never writes.
        try FileManager.default.createDirectory(at: root.appendingPathComponent("not-a-uuid"), withIntermediateDirectories: false)

        // A new process: nothing live, nothing held.
        let relaunched = store()
        let report = await relaunched.sweep()
        XCTAssertEqual(report.removedIncomplete, 2)
        XCTAssertEqual(report.removedResolved, 1)
        XCTAssertEqual(report.keptUnresolved, 2)
        XCTAssertEqual(report.removedSidecars, 1)
        XCTAssertEqual(contents(root), [unresolved.id.uuidString, uncertain.id.uuidString, "not-a-uuid"].sorted())
        let remaining = await relaunched.unresolvedArtifacts().map(\.operationID)
        XCTAssertEqual(Set(remaining), [unresolved.id, uncertain.id])
        let again = await relaunched.sweep()
        XCTAssertEqual(again, ExportSweepReport(removedIncomplete: 0, removedResolved: 0, keptUnresolved: 2, removedSidecars: 0), "idempotent")
    }

    func testSweepNeverTouchesLiveOrHeldOperations() async throws {
        let store = store()
        let live = try await store.beginOperation()
        try finish(live)
        let held = try await store.beginOperation()
        try finish(held, sidecar: false)
        _ = try await store.commit(held, projectID: UUID(), fingerprint: "h", durationSeconds: 1)
        _ = try await store.setPhotos(.saved, operationID: held.id)
        let report = await store.sweep()
        XCTAssertEqual(report, ExportSweepReport())
        XCTAssertTrue(FileManager.default.fileExists(atPath: live.outputURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: held.outputURL.path))
        await store.release(operationID: held.id)
        let after = await store.sweep()
        XCTAssertEqual(after.removedResolved, 1)
    }
}
