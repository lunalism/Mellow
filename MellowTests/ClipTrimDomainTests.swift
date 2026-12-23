import CoreData
import SwiftData
import XCTest
@testable import Mellow

/// Phase 7 Trim domain and persistence: non-destructive trim metadata, the original accepted editable end
/// (owner decision 2026-12-15: recorded at the first Trim, never derived from a shortened range, never moved by
/// a re-trim, kept across relaunch; `sourceDuration` keeps its meaning), the frame grid, and the store migration.
@MainActor
final class ClipTrimDomainTests: XCTestCase {
    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    /// A normalized import as Phase 6 stores it: `sourceDuration` = working-file duration (here 1/30 s of padding
    /// past the accepted source), `trimDuration` = accepted source duration.
    private func normalizedClip(projectID: UUID = UUID(), order: Int = 0) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/n-\(order).mov"),
                     sourceDuration: time(1920), trimStart: .zero, trimDuration: time(1900), sortOrder: order)
    }

    // MARK: - Editable end

    func testUntrimmedClipResolvesTheAcceptedRangeNotTheWorkingFileDuration() throws {
        let clip = try normalizedClip()
        XCTAssertNil(clip.editableEnd, "no Trim yet: nothing recorded")
        XCTAssertEqual(clip.acceptedEditableEnd, time(1900))
        XCTAssertEqual(clip.sourceDuration, time(1920), "sourceDuration keeps the working-file meaning")
    }

    func testFirstTrimRecordsTheOriginalEndAndReTrimKeepsIt() throws {
        let clip = try normalizedClip()
        let first = try clip.trimmed(start: time(300), duration: time(900))
        XCTAssertEqual(first.editableEnd, time(1900), "recorded from the untrimmed range")
        XCTAssertEqual(first.acceptedEditableEnd, time(1900), "not derived from the shortened range")
        // A re-trim may grow back to the original end, never into the padding.
        let regrown = try first.trimmed(start: .zero, duration: time(1900))
        XCTAssertEqual(regrown.editableEnd, time(1900))
        XCTAssertThrowsError(try first.trimmed(start: .zero, duration: time(1920))) {
            XCTAssertEqual($0 as? DomainValidationError, .trimRangeExceedsEditableEnd)
        }
        XCTAssertThrowsError(try first.trimmed(start: time(30), duration: time(1880))) {
            XCTAssertEqual($0 as? DomainValidationError, .trimRangeExceedsEditableEnd)
        }
    }

    func testTrimKeepsIdentityOrderMediaFramingAndSourceDuration() throws {
        let framing = ClipFraming(normalizedCenterX: 0.4, normalizedCenterY: 0.5, scale: 1.2)
        let clip = try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/r.mov"),
                                sourceDuration: .seconds(4), trimDuration: .seconds(4), framing: framing, sortOrder: 3)
        let trimmed = try clip.trimmed(start: time(300), duration: time(1620))
        XCTAssertEqual(trimmed.id, clip.id)
        XCTAssertEqual(trimmed.projectID, clip.projectID)
        XCTAssertEqual(trimmed.sourceKind, clip.sourceKind)
        XCTAssertEqual(trimmed.mediaRelativePath, clip.mediaRelativePath)
        XCTAssertEqual(trimmed.createdAt, clip.createdAt)
        XCTAssertEqual(trimmed.sourceDuration, clip.sourceDuration)
        XCTAssertEqual(trimmed.framing, framing)
        XCTAssertEqual(trimmed.sortOrder, 3)
        XCTAssertNil(trimmed.deletion)
        XCTAssertEqual(trimmed.trimStart, time(300))
        XCTAssertEqual(trimmed.trimDuration, time(1620))
    }

    func testFractionalResultsBelowOneSecondAreAllowedAndZeroOrOverFiveAreNot() throws {
        let clip = try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/r.mov"),
                                sourceDuration: .seconds(5), trimDuration: .seconds(5), sortOrder: 0)
        XCTAssertEqual(try clip.trimmed(start: time(60), duration: time(60)).trimDuration, time(60), "0.1 s")
        XCTAssertEqual(try clip.trimmed(start: .zero, duration: time(780)).trimDuration, time(780), "1.3 s")
        XCTAssertThrowsError(try clip.trimmed(start: time(60), duration: .zero))
        XCTAssertThrowsError(try clip.trimmed(start: .zero, duration: time(3001)))
        XCTAssertThrowsError(try clip.trimmed(start: time(-1), duration: time(60)))
    }

    /// ADR-029 amendment (2026-12-23): a 5.2 s clip trims within the 5.2 s ceiling; the trimming minimum is unchanged.
    func testFivePointTwoSecondClipTrimsWithinTheNewCeiling() throws {
        let clip = try VlogClip(projectID: UUID(), sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/l.mov"),
                                sourceDuration: time(3120), trimDuration: time(3120), sortOrder: 0)
        XCTAssertEqual(try clip.trimmed(start: .zero, duration: time(3060)).trimDuration, time(3060), "5.1 s")
        XCTAssertEqual(try clip.trimmed(start: time(60), duration: time(3060)).trimDuration, time(3060), "5.1 s from 0.1 s")
        XCTAssertEqual(try clip.trimmed(start: .zero, duration: time(3120)).trimDuration, time(3120), "the whole 5.2 s")
        XCTAssertThrowsError(try clip.trimmed(start: .zero, duration: time(3121)), "never past the ceiling or the media")
        let grid = try ClipTrimGrid(frameDuration: try MediaTime(value: 1, timescale: 30), editableEnd: time(3120))
        let end = try XCTUnwrap(ClipTrimPolicy.end(near: 5.2, start: .zero, grid: grid))
        XCTAssertTrue(end.isSameTime(as: time(3120)), "the end handle reaches the full 5.2 s")
    }

    func testLegacyClipWithoutRecordedEndAndAShortenedRangeIsNeverTrimmed() throws {
        // Not producible by the app (every Trim records the end), but a stored row in this shape must not be guessed.
        let clip = try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/r.mov"),
                                sourceDuration: .seconds(4), trimStart: time(300), trimDuration: time(600), sortOrder: 0)
        XCTAssertNil(clip.acceptedEditableEnd)
        XCTAssertThrowsError(try clip.trimmed(start: .zero, duration: time(600))) {
            XCTAssertEqual($0 as? DomainValidationError, .editableEndUnresolvable)
        }
    }

    func testStoredEditableEndIsValidated() {
        let path = try! RelativeMediaPath("p/r.mov")
        XCTAssertThrowsError(try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: path, sourceDuration: time(1800),
                                          trimDuration: time(1200), editableEnd: time(1860), sortOrder: 0)) {
            XCTAssertEqual($0 as? DomainValidationError, .invalidEditableEnd)
        }
        XCTAssertThrowsError(try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: path, sourceDuration: time(1800),
                                          trimDuration: time(1200), editableEnd: time(900), sortOrder: 0)) {
            XCTAssertEqual($0 as? DomainValidationError, .trimRangeExceedsEditableEnd)
        }
    }

    func testProjectTrimChangesOnlyThatClipAndMatchesTheNineClipRegression() throws {
        // The nine-clip fixture (device validation project durations): 32.462 s.
        let durations: [Int64] = [2260, 2399, 1800, 2399, 2260, 1800, 2399, 2260, 1900]
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), sortOrder: index)
        }
        var project = try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
        XCTAssertTrue(project.totalDuration.isSameTime(as: time(19477)))
        let before = project.clips
        try project.trimClip(id: clips[4].id, start: time(300), duration: time(1620))
        XCTAssertTrue(project.clips[4].trimDuration.isSameTime(as: time(1620)), "2.7 s selected")
        XCTAssertTrue(project.totalDuration.isSameTime(as: time(18837)), "31.395 s")
        XCTAssertEqual(ClipDurationText.string(project.totalDuration), L("%.1fs", 31.4))
        XCTAssertEqual(project.clips.map(\.id), before.map(\.id), "order unchanged")
        for index in project.clips.indices where index != 4 { XCTAssertEqual(project.clips[index], before[index]) }
        XCTAssertThrowsError(try project.trimClip(id: UUID(), start: .zero, duration: time(60)))
    }

    // MARK: - Frame grid

    func testThirtyFpsGridSnapsToFramesWithAOneTenthMinimum() throws {
        let grid = try ClipTrimGrid(frameDuration: time(1, 30), editableEnd: time(2260))
        XCTAssertEqual(grid.positions.count, 114, "113 whole frames + the off-grid editable end")
        XCTAssertTrue(grid.positions.last!.isSameTime(as: time(2260)))
        let start = try XCTUnwrap(ClipTrimPolicy.start(near: 0.51, end: time(2260), grid: grid))
        XCTAssertTrue(start.isSameTime(as: time(300)), "frame 15 = 0.5 s")
        let end = try XCTUnwrap(ClipTrimPolicy.end(near: 3.19, start: start, grid: grid))
        XCTAssertTrue(end.isSameTime(as: time(1920)), "frame 96 = 3.2 s")
        XCTAssertTrue((end - start).isSameTime(as: time(1620)))
        // Past the last frame the end handle rests exactly on the editable end.
        XCTAssertTrue(try XCTUnwrap(ClipTrimPolicy.end(near: 9, start: start, grid: grid)).isSameTime(as: time(2260)))
        // The minimum: three 30 fps frames = 0.1 s.
        let nearEnd = try XCTUnwrap(ClipTrimPolicy.end(near: 0.5, start: start, grid: grid))
        XCTAssertTrue(nearEnd.isSameTime(as: time(360)))
        let nearStart = try XCTUnwrap(ClipTrimPolicy.start(near: 3.2, end: end, grid: grid))
        XCTAssertTrue(nearStart.isSameTime(as: time(1860)))
        XCTAssertEqual(ClipTrimPolicy.adjustmentStep(for: grid), 0.1, accuracy: 1e-9)
    }

    func testTwentyFourFpsGridUsesItsOwnFrames() throws {
        let grid = try ClipTrimGrid(frameDuration: time(25), editableEnd: time(1900))
        XCTAssertEqual(grid.positions.count, 77, "76 frames exactly: the end is a frame boundary")
        let end = try XCTUnwrap(ClipTrimPolicy.end(near: 3.2, start: .zero, grid: grid))
        XCTAssertTrue(end.isSameTime(as: time(1900)), "3.2 s lies past the range: the end rests on frame 76, the editable end")
        let start = try XCTUnwrap(ClipTrimPolicy.start(near: 0.5, end: end, grid: grid))
        XCTAssertTrue(start.isSameTime(as: time(300)), "frame 12")
        let shortest = try XCTUnwrap(ClipTrimPolicy.end(near: 0, start: start, grid: grid))
        XCTAssertTrue((shortest - start).isSameTime(as: time(75)), "three 24 fps frames = 0.125 s, the first to reach 0.1 s")
        XCTAssertEqual(ClipTrimPolicy.adjustmentStep(for: grid), 0.125, accuracy: 1e-9)
    }

    func testFrameDurationFollowsTheCadenceRule() {
        XCTAssertEqual(ClipTrimPolicy.frameDuration(minFrameDuration: time(20), nominalFrameRate: 24), time(20))
        XCTAssertEqual(ClipTrimPolicy.frameDuration(minFrameDuration: nil, nominalFrameRate: 24).seconds, 1.0 / 24, accuracy: 1e-12)
        XCTAssertEqual(ClipTrimPolicy.frameDuration(minFrameDuration: .zero, nominalFrameRate: .nan), time(1, 30))
        XCTAssertEqual(ClipTrimPolicy.frameDuration(minFrameDuration: nil, nominalFrameRate: nil), time(1, 30))
    }

    func testTooShortRangeCannotBeTrimmed() throws {
        XCTAssertFalse(try ClipTrimGrid(frameDuration: time(1, 30), editableEnd: time(1, 30)).canTrim)
        XCTAssertTrue(try ClipTrimGrid(frameDuration: time(1, 30), editableEnd: time(60)).canTrim)
    }

    // MARK: - Persistence

    func testEditableEndRoundTripsAndSurvivesReopen() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trim-\(UUID().uuidString).store")
        defer { removeStore(at: url) }
        let projectID = UUID()
        var project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: [try normalizedClip(projectID: projectID)])
        let clipID = project.clips[0].id
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
            try repository.create(project)
            XCTAssertNil(try repository.project(id: projectID)?.clips.first?.editableEnd, "an untrimmed Clip stores no end")
            try project.trimClip(id: clipID, start: time(300), duration: time(900))
            try repository.update(project)
        }
        // Relaunch: a new container on the same store.
        // The container must outlive its context (a released container invalidates the context).
        let reopenedContainer = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let reopened = SwiftDataProjectRepository(modelContext: reopenedContainer.mainContext)
        let clip = try XCTUnwrap(try reopened.project(id: projectID)?.clips.first)
        XCTAssertEqual(clip.editableEnd, time(1900))
        XCTAssertEqual(clip.trimStart, time(300))
        XCTAssertEqual(clip.trimDuration, time(900))
        XCTAssertEqual(clip.sourceDuration, time(1920))
        XCTAssertNoThrow(try clip.trimmed(start: .zero, duration: time(1900)), "re-trim after relaunch reaches the original end")
        XCTAssertThrowsError(try clip.trimmed(start: .zero, duration: time(1920)), "never the padding")
    }

    func testHalfWrittenEditableEndIsInvalidMetadata() throws {
        let clip = PersistedVlogClip(clip: try normalizedClip())
        clip.editableEndValue = 1900
        XCTAssertThrowsError(try clip.domainValue(projectID: UUID())) {
            XCTAssertEqual($0 as? ProjectRepositoryError, .invalidPersistedMetadata)
        }
    }

    /// A store written by the pre-Phase-7 schema (no editable-end attributes) opens with the new schema: lightweight
    /// migration, every Clip reads back with no recorded end, and its first Trim records the untrimmed range.
    func testPrePhaseSevenStoreMigratesAndFirstTrimRecordsTheOriginalEnd() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("legacy-\(UUID().uuidString).store")
        defer { removeStore(at: url) }
        let projectID = UUID(), clipID = UUID()
        try writeLegacyStore(at: url, projectID: projectID, clipID: clipID)

        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        var project = try XCTUnwrap(try repository.project(id: projectID))
        let legacy = try XCTUnwrap(project.clips.first)
        XCTAssertEqual(legacy.id, clipID)
        XCTAssertNil(legacy.editableEnd)
        XCTAssertEqual(legacy.sourceDuration, time(1920))
        XCTAssertEqual(legacy.acceptedEditableEnd, time(1900))

        try project.trimClip(id: clipID, start: time(300), duration: time(900))
        try repository.update(project)
        let reread = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: projectID)?.clips.first)
        XCTAssertEqual(reread.editableEnd, time(1900), "persisted with the first Trim, from the untrimmed range")
        XCTAssertEqual(reread.sourceDuration, time(1920))
    }

    // MARK: - Helpers

    /// Writes one Project with one untrimmed normalized Clip through Core Data, using the CURRENT SwiftData model
    /// minus the Phase 7 attributes: exactly the shape of a store the previous app version wrote.
    private func writeLegacyStore(at url: URL, projectID: UUID, clipID: UUID) throws {
        let model = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: [PersistedVlogProject.self, PersistedVlogClip.self]))
        let legacy = try XCTUnwrap(model.copy() as? NSManagedObjectModel)
        let clipEntity = try XCTUnwrap(legacy.entitiesByName["PersistedVlogClip"])
        clipEntity.properties = clipEntity.properties.filter { !$0.name.hasPrefix("editableEnd") }
        XCTAssertNil(clipEntity.attributesByName["editableEndValue"])

        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: legacy)
        _ = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(.mainQueue)
        context.persistentStoreCoordinator = coordinator
        let now = Date()
        let projectObject = NSManagedObject(entity: try XCTUnwrap(legacy.entitiesByName["PersistedVlogProject"]), insertInto: context)
        projectObject.setValue(projectID, forKey: "id")
        projectObject.setValue(now, forKey: "createdAt")
        projectObject.setValue(now, forKey: "updatedAt")
        projectObject.setValue(ProjectOrientation.portrait9x16.rawValue, forKey: "orientationRawValue")
        let clipObject = NSManagedObject(entity: clipEntity, insertInto: context)
        let values: [String: Any] = [
            "id": clipID, "sourceKindRawValue": ClipSourceKind.imported.rawValue, "mediaRelativePath": "p/legacy.mov", "createdAt": now,
            "sourceDurationValue": Int64(1920), "sourceDurationTimescale": Int32(600), "trimStartValue": Int64(0),
            "trimStartTimescale": Int32(600), "trimDurationValue": Int64(1900), "trimDurationTimescale": Int32(600), "sortOrder": 0,
        ]
        for (key, value) in values { clipObject.setValue(value, forKey: key) }
        clipObject.setValue(projectObject, forKey: "project")
        try context.save()
        for store in coordinator.persistentStores { try coordinator.remove(store) }
    }

    private func removeStore(at url: URL) {
        for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
    }
}
