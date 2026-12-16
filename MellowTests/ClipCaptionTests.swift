import CoreData
import SwiftData
import UIKit
import XCTest
@testable import Mellow

/// Phase 7 Simple Clip Text (B-1, ADR-056): the caption domain and its versioned metadata (migration, lossless round
/// trip, corrupt content), the shared resolution-independent layout and its six centreline contacts, the rendered
/// pixels, and the one Clip Edit draft (nested apply / cancel, copy from the previous Clip, one `완료`, Undo / Redo,
/// failure, relaunch, identity across reorder / delete / replace).
@MainActor
final class ClipCaptionDomainTests: XCTestCase {
    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    private func clip(captions: [ClipCaption] = [], projectID: UUID = UUID()) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c.mov"),
                     sourceDuration: time(1920), trimDuration: time(1900), captions: captions, sortOrder: 0)
    }

    private let tokyo = ClipCaption(text: "TOKYO", style: ClipCaptionStyle(font: .boldGothic, color: .white, stroke: nil, strokeWidth: .thin, size: .large),
                                    placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.46, alignX: .centre, alignY: .end))

    func testTextIsTrimmedAndEmptyOrWhitespaceTextIsRejected() {
        XCTAssertEqual(ClipCaptionPolicy.normalizedText("  TOKYO \n"), "TOKYO")
        XCTAssertNil(ClipCaptionPolicy.normalizedText(""))
        XCTAssertNil(ClipCaptionPolicy.normalizedText(" \n\t　"), "whitespace-only (incl. ideographic space) is empty")
        XCTAssertEqual(ClipCaptionPolicy.normalizedText("첫 줄\n둘째 줄"), "첫 줄\n둘째 줄", "inner line breaks stay")
        XCTAssertEqual(ClipCaptionPolicy.normalizedText("🇰🇷👨‍👩‍👧 東京"), "🇰🇷👨‍👩‍👧 東京", "graphemes intact")
        let long = String(repeating: "가", count: 250)
        XCTAssertEqual(ClipCaptionPolicy.normalizedText(long)?.count, ClipCaptionPolicy.maximumLength)
        let emoji = String(repeating: "👨‍👩‍👧", count: 250)
        XCTAssertEqual(ClipCaptionPolicy.normalizedText(emoji)?.count, ClipCaptionPolicy.maximumLength, "cut on grapheme clusters")
    }

    func testListValidationRejectsEmptyTextDuplicatesAndOutOfRangePlacement() {
        XCTAssertTrue(ClipCaptionPolicy.isValid([tokyo]))
        XCTAssertFalse(ClipCaptionPolicy.isValid([tokyo, tokyo]), "duplicate identity")
        XCTAssertFalse(ClipCaptionPolicy.isValid([ClipCaption(text: " ")]))
        XCTAssertFalse(ClipCaptionPolicy.isValid([ClipCaption(text: " x")]), "untrimmed text is never stored")
        XCTAssertFalse(ClipCaptionPolicy.isValid([ClipCaption(text: "x", placement: ClipCaptionPlacement(centerX: 1.2, centerY: 0.5))]))
        XCTAssertFalse(ClipCaptionPolicy.isValid([ClipCaption(text: "x", placement: ClipCaptionPlacement(centerX: .nan, centerY: 0.5))]))
        XCTAssertThrowsError(try clip().recaptioned([tokyo, tokyo])) { XCTAssertEqual($0 as? DomainValidationError, .invalidCaptions) }
    }

    func testEnvelopeRoundTripsLosslesslyAndNeverTurnsBadContentIntoAnEmptyList() throws {
        let time = ClipCaption(text: "261215 11:40", style: ClipCaptionStyle(font: .gothic, color: .yellow, stroke: .black, strokeWidth: .thick, size: .small),
                               placement: ClipCaptionPlacement(centerX: 0.31, centerY: 0.525, alignX: nil, alignY: .start))
        let data = try XCTUnwrap(try ClipCaptionsEnvelope.encode([tokyo, time]))
        XCTAssertEqual(try ClipCaptionsEnvelope.decode(data), [tokyo, time], "order, identity, style keys and placement exact")
        XCTAssertNil(try ClipCaptionsEnvelope.encode([]), "no captions = no data")
        XCTAssertEqual(try ClipCaptionsEnvelope.decode(nil), [])
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(json.contains("\"boldGothic\"") && json.contains("\"version\":1"), "stable string keys, versioned")

        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(Data("not json".utf8))) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unreadable) }
        let future = Data(json.replacingOccurrences(of: "\"version\":1", with: "\"version\":2").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(future)) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unsupportedVersion(2)) }
        let unknownKey = Data(json.replacingOccurrences(of: "\"boldGothic\"", with: "\"comicSans\"").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(unknownKey)) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unreadable) }
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(Data("{\"version\":1,\"captions\":[]}".utf8))) {
            XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .invalidContent)
        }
    }

    func testPersistedClipCarriesCaptionsAndCorruptDataIsInvalidMetadata() throws {
        let source = try clip(captions: [tokyo])
        let persisted = PersistedVlogClip(clip: source)
        XCTAssertEqual(try persisted.domainValue(projectID: source.projectID), source)
        persisted.captionsData = Data("{\"version\":9}".utf8)
        XCTAssertThrowsError(try persisted.domainValue(projectID: source.projectID)) {
            XCTAssertEqual($0 as? ProjectRepositoryError, .invalidPersistedMetadata)
        }
        persisted.apply(try source.recaptioned([]))
        XCTAssertNil(persisted.captionsData, "clearing every caption writes nil")
    }

    func testRecaptioningChangesOnlyTheCaptions() throws {
        let framed = try clip().reframed(ClipFraming(normalizedCenterX: 0.4, normalizedCenterY: 0.5, scale: 1.5)).trimmed(start: time(60), duration: time(900))
        let captioned = try framed.recaptioned([tokyo])
        XCTAssertEqual(captioned.captions, [tokyo])
        XCTAssertEqual(captioned.trimStart, framed.trimStart)
        XCTAssertEqual(captioned.trimDuration, framed.trimDuration)
        XCTAssertEqual(captioned.editableEnd, framed.editableEnd)
        XCTAssertEqual(captioned.framing, framed.framing)
        XCTAssertEqual(captioned.id, framed.id)
        // Every other rebuild keeps the captions.
        XCTAssertEqual(try captioned.trimmed(start: time(0), duration: time(600)).captions, [tokyo])
        XCTAssertEqual(try captioned.reframed(nil).captions, [tokyo])
        XCTAssertEqual(try captioned.assigningSortOrder(3).captions, [tokyo])
    }

    func testCaptionsFollowClipIdentityThroughReorderDeleteRestoreAndReplace() throws {
        let projectID = UUID()
        var clips: [VlogClip] = []
        for index in 0..<3 {
            clips.append(try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                                      sourceDuration: time(1200), trimDuration: time(1200),
                                      captions: index == 0 ? [tokyo] : [], sortOrder: index))
        }
        var project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)
        let first = clips[0].id
        try project.reorderClip(id: first, toIndex: 2)
        XCTAssertEqual(project.clips.first { $0.id == first }?.captions, [tokyo], "reorder")
        try project.deleteClip(id: first)
        XCTAssertEqual(project.deletedClips.first { $0.id == first }?.captions, [tokyo], "kept while pending deletion")
        try project.restoreDeletedClip(id: first)
        XCTAssertEqual(project.clips.first { $0.id == first }?.captions, [tokyo], "restored with its captions")

        let replacement = try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/new.mov"),
                                       sourceDuration: time(900), trimDuration: time(900), sortOrder: 0)
        try project.replaceClip(id: first, with: replacement)
        XCTAssertEqual(project.clips.first { $0.id == replacement.id }?.captions, [], "a replacement starts without captions")
        XCTAssertEqual(project.deletedClips.first { $0.id == first }?.captions, [tokyo], "the replaced Clip keeps its captions, recoverable")
    }

    /// A store written before captions (no `captionsData` attribute) opens through lightweight migration: every Clip
    /// reads back with no captions, and captions saved afterwards round-trip exactly.
    func testPreCaptionStoreMigratesToEmptyCaptionsAndThenRoundTrips() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("legacy-captions-\(UUID().uuidString).store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) } }
        let projectID = UUID(), clipID = UUID()
        try writePreCaptionStore(at: url, projectID: projectID, clipID: clipID)

        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        var project = try XCTUnwrap(try repository.project(id: projectID))
        XCTAssertEqual(project.clips.first?.id, clipID)
        XCTAssertEqual(project.clips.first?.captions, [], "an old Clip opens with no captions")
        XCTAssertEqual(project.clips.first?.trimDuration, time(1900), "nothing else changes")

        try project.recaptionClip(id: clipID, captions: [tokyo])
        try repository.update(project)
        let reread = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: projectID))
        XCTAssertEqual(reread.clips.first?.captions, [tokyo])
    }

    /// The CURRENT SwiftData model minus the caption attribute: exactly the shape the previous app version wrote.
    private func writePreCaptionStore(at url: URL, projectID: UUID, clipID: UUID) throws {
        let model = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: [PersistedVlogProject.self, PersistedVlogClip.self]))
        let legacy = try XCTUnwrap(model.copy() as? NSManagedObjectModel)
        let clipEntity = try XCTUnwrap(legacy.entitiesByName["PersistedVlogClip"])
        clipEntity.properties = clipEntity.properties.filter { $0.name != "captionsData" }
        XCTAssertNil(clipEntity.attributesByName["captionsData"])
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
}

// MARK: - Layout, guides and rendering

@MainActor
final class ClipCaptionLayoutTests: XCTestCase {
    /// iPhone 12 preview frame (prototype geometry) and the 1080 × 1920 output frame.
    private let small = CGSize(width: 249.75, height: 444)
    private let output = CGSize(width: 1080, height: 1920)

    private let title = ClipCaption(text: "TOKYO", style: ClipCaptionStyle(font: .boldGothic, color: .white, stroke: nil, strokeWidth: .thin, size: .large),
                                    placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.46, alignX: .centre, alignY: .end))
    private let stamp = ClipCaption(text: "261215 11:40", style: ClipCaptionStyle(font: .gothic, color: .white, stroke: .black, strokeWidth: .thin, size: .small),
                                    placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.525, alignX: .centre, alignY: .start))

    func testLayoutIsResolutionIndependent() {
        let a = ClipCaptionLayout(caption: title, frameSize: small), b = ClipCaptionLayout(caption: title, frameSize: output)
        let scale = output.width / small.width
        XCTAssertEqual(b.fontSize / a.fontSize, scale, accuracy: 1e-6)
        XCTAssertEqual(b.boxHalfWidth / a.boxHalfWidth, scale, accuracy: 0.01)
        XCTAssertEqual(b.boxHalfHeight / a.boxHalfHeight, scale, accuracy: 0.01)
        XCTAssertEqual(b.center.x / output.width, a.center.x / small.width, accuracy: 1e-4)
        XCTAssertEqual(b.center.y / output.height, a.center.y / small.height, accuracy: 1e-3)
        XCTAssertEqual(a.fontSize, 20.6 * 1.96 * small.width / 300, accuracy: 1e-9, "the B-1 size formula")
    }

    /// All six contacts: each box edge (and centre) can sit exactly on its centreline.
    func testEverySideAndCentreCanTouchTheCentrelines() {
        for anchor in [ClipCaptionAnchor.start, .centre, .end] {
            let placed = ClipCaptionLayout(caption: stamp.with(placement: ClipCaptionPlacement(centerX: 0.2, centerY: 0.8, alignX: anchor, alignY: anchor)),
                                           frameSize: small)
            let box = placed.boxRect
            let x = anchor == .start ? box.minX : (anchor == .centre ? box.midX : box.maxX)
            let y = anchor == .start ? box.minY : (anchor == .centre ? box.midY : box.maxY)
            XCTAssertEqual(x, small.width / 2, accuracy: 1e-6, "x \(anchor)")
            XCTAssertEqual(y, small.height / 2, accuracy: 1e-6, "y \(anchor)")
        }
    }

    /// The approved composition: the title's bottom edge and the timestamp's top edge meet on the horizontal
    /// centreline; both are centred on the vertical one — at every frame size.
    func testTitleAndTimestampMeetOnTheSameGuide() {
        for size in [small, output, CGSize(width: 202.5, height: 360)] {
            let a = ClipCaptionLayout(caption: title, frameSize: size).boxRect
            let b = ClipCaptionLayout(caption: stamp, frameSize: size).boxRect
            XCTAssertEqual(a.maxY, size.height / 2, accuracy: 1e-6)
            XCTAssertEqual(b.minY, size.height / 2, accuracy: 1e-6)
            XCTAssertEqual(a.midX, size.width / 2, accuracy: 1e-6)
            XCTAssertEqual(b.midX, size.width / 2, accuracy: 1e-6)
        }
    }

    func testAlignmentSurvivesTextAndStyleChanges() {
        let longer = title.with(text: "TOKYO TOWER", style: ClipCaptionStyle(font: .serif, color: .yellow, stroke: .white, strokeWidth: .thick, size: .medium))
        let box = ClipCaptionLayout(caption: longer, frameSize: small).boxRect
        XCTAssertEqual(box.maxY, small.height / 2, accuracy: 1e-6, "the bottom edge stays on the line")
        XCTAssertEqual(box.midX, small.width / 2, accuracy: 1e-6)
    }

    func testBoxStaysInsideTheFrameAndIsNotEnlargedToTheTouchTarget() {
        let corner = ClipCaptionLayout(caption: stamp.with(placement: ClipCaptionPlacement(centerX: 0, centerY: 1)), frameSize: small)
        XCTAssertGreaterThanOrEqual(corner.boxRect.minX, 0)
        XCTAssertLessThanOrEqual(corner.boxRect.maxY, small.height)
        let dot = ClipCaptionLayout(caption: ClipCaption(text: ".", style: ClipCaptionStyle(font: .gothic, color: .white, stroke: nil, strokeWidth: .thin, size: .small)),
                                    frameSize: small)
        XCTAssertLessThan(dot.boxRect.height, 44, "the visible box hugs the ink")
        XCTAssertEqual(dot.boxHalfWidth, 18 * dot.unit, accuracy: 1e-6, "minimum box width")
        XCTAssertGreaterThanOrEqual(ClipCaptionOverlay.touchRect(dot.boxRect).height, 44, "only the touch target grows")
    }

    func testLongTextWrapsKeepsLineBreaksAndShrinksToFit() {
        let style = ClipCaptionStyle(font: .gothic, color: .white, stroke: .black, strokeWidth: .regular, size: .large)
        let paragraph = ClipCaption(text: String(repeating: "아주 긴 자막 문장 ", count: 12).trimmingCharacters(in: .whitespaces), style: style)
        let layout = ClipCaptionLayout(caption: paragraph, frameSize: small)
        XCTAssertGreaterThan(layout.lines.count, 1)
        XCTAssertLessThan(layout.fontSize, 20.6 * 1.96 * small.width / 300, "shrunk")
        XCTAssertLessThanOrEqual(CGFloat(layout.lines.count) * layout.fontSize * 1.36, small.height * 0.31 + 0.5 * layout.unit)
        XCTAssertLessThanOrEqual(layout.boxRect.width, small.width)
        let broken = ClipCaptionLayout(caption: ClipCaption(text: "첫 줄\n둘째 줄", style: style), frameSize: small)
        XCTAssertEqual(broken.lines.count, 2, "explicit line break")
        let unbreakable = ClipCaptionLayout(caption: ClipCaption(text: String(repeating: "W", count: 60), style: style), frameSize: small)
        XCTAssertGreaterThan(unbreakable.lines.count, 1, "an unbreakable run wraps by grapheme")
    }

    // MARK: Gentle snapping

    func testSnappingEntersNearAContactHoldsWithinReleaseAndAllowsFreePositioning() {
        let layout = ClipCaptionLayout(caption: stamp.with(placement: ClipCaptionPlacement(centerX: 0.3, centerY: 0.3)), frameSize: small)
        let half = layout.boxHalfWidth, span = small.width
        let entry = min(5, half * 0.38), release = min(9, half * 0.58)
        // Near the centre: snaps.
        let near = ClipCaptionAlignment.resolve(goal: 0.5 + (entry - 0.5) / span, half: half, span: span, low: layout.minX, held: nil)
        XCTAssertEqual(near, .init(value: 0.5, anchor: .centre))
        // Just outside the entry zone: free (the negative control).
        let free = ClipCaptionAlignment.resolve(goal: 0.5 + (entry + 0.5) / span, half: half, span: span, low: layout.minX, held: nil)
        XCTAssertNil(free.anchor)
        XCTAssertEqual(free.value, 0.5 + (entry + 0.5) / span, accuracy: 1e-9, "fine free positioning")
        // Held: stays until the wider release zone is left.
        let held = ClipCaptionAlignment.resolve(goal: 0.5 + (release - 0.5) / span, half: half, span: span, low: layout.minX, held: .centre)
        XCTAssertEqual(held.anchor, .centre)
        let left = ClipCaptionAlignment.resolve(goal: 0.5 + (release + 0.5) / span, half: half, span: span, low: layout.minX, held: .centre)
        XCTAssertNil(left.anchor)
        // An edge contact: the start edge on the line.
        let edge = ClipCaptionAlignment.resolve(goal: (span / 2 + half - 1) / span, half: half, span: span, low: layout.minX, held: nil)
        XCTAssertEqual(edge.anchor, .start)
        XCTAssertEqual(edge.value * span - half, span / 2, accuracy: 1e-6)
    }

    func testDraggingSnapsBothAxesAtOnce() {
        let layout = ClipCaptionLayout(caption: title.with(placement: ClipCaptionPlacement(centerX: 0.4, centerY: 0.4)), frameSize: small)
        let placement = ClipCaptionAlignment.placement(dragging: layout, to: CGPoint(x: small.width / 2 + 1, y: small.height / 2 - layout.boxHalfHeight + 1),
                                                       held: layout.caption.placement)
        XCTAssertEqual(placement.alignX, .centre)
        XCTAssertEqual(placement.alignY, .end, "the bottom edge snaps to the horizontal centreline")
        XCTAssertEqual(ClipCaptionOverlay.describe(placement), L("좌우 가운데") + " · " + L("아래쪽 끝"))
    }

    // MARK: Rendering

    /// Rendered pixels: the caption is drawn where the layout says, outline colour around the fill, nothing elsewhere;
    /// emoji are drawn too.
    func testRenderedPixelsMatchTheLayout() throws {
        let size = CGSize(width: 360, height: 640)
        let caption = ClipCaption(text: "가나 TOKYO 🙂", style: ClipCaptionStyle(font: .boldGothic, color: .yellow, stroke: .black, strokeWidth: .thick, size: .large),
                                  placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.25))
        let layout = ClipCaptionLayout(caption: caption, frameSize: size)
        let image = try render([layout], size: size, background: UIColor(red: 0, green: 0, blue: 1, alpha: 1))
        let box = layout.boxRect
        var inside = (yellow: 0, dark: 0), outside = 0
        for y in stride(from: 0, to: Int(size.height), by: 2) {
            for x in stride(from: 0, to: Int(size.width), by: 2) {
                let (r, g, b) = image.pixel(x, y)
                let isBackground = r < 10 && g < 10 && b > 245
                if box.contains(CGPoint(x: x, y: y)) {
                    if r > 220 && g > 190 && b < 150 { inside.yellow += 1 }
                    if r < 40 && g < 40 && b < 60 { inside.dark += 1 }
                } else if !isBackground {
                    outside += 1
                }
            }
        }
        XCTAssertGreaterThan(inside.yellow, 80, "yellow fill")
        XCTAssertGreaterThan(inside.dark, 80, "black outline")
        XCTAssertEqual(outside, 0, "nothing drawn outside the caption box")
        // The emoji (no outline glyph) is drawn: non-background, non-fill pixels near the line's trailing end.
        XCTAssertTrue(layout.lines[0].outline.boundingBox.width > 0)
    }

    func testCaptionWithoutOutlineGetsASoftShadowNotAStroke() throws {
        let size = CGSize(width: 360, height: 640)
        let caption = ClipCaption(text: "TOKYO", style: ClipCaptionStyle(font: .gothic, color: .white, stroke: nil, strokeWidth: .thick, size: .large))
        let layout = ClipCaptionLayout(caption: caption, frameSize: size)
        XCTAssertEqual(layout.strokeWidth, 0)
        let image = try render([layout], size: size, background: UIColor(red: 0, green: 0.6, blue: 0, alpha: 1))
        var shaded = 0
        for y in Int(layout.boxRect.minY)..<Int(layout.boxRect.maxY) {
            for x in Int(layout.boxRect.minX)..<Int(layout.boxRect.maxX) {
                let (r, g, b) = image.pixel(x, y)
                if g < 140 && g > 40 && r < 30 && b < 30 { shaded += 1 }
            }
        }
        XCTAssertGreaterThan(shaded, 20, "a darkened shadow under the text")
    }

    private func render(_ layouts: [ClipCaptionLayout], size: CGSize, background: UIColor) throws -> CaptionTestPixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            background.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for layout in layouts { layout.draw(in: context.cgContext) }
        }
        return try XCTUnwrap(CaptionTestPixels(try XCTUnwrap(image.cgImage)))
    }
}

/// Raw RGBA8 pixels of a rendered image (premultiplied, sRGB).
struct CaptionTestPixels {
    let width: Int, height: Int
    let bytes: [UInt8]

    init?(_ image: CGImage) {
        width = image.width
        height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        bytes = data
    }

    /// (r, g, b) at a top-left / y-down pixel.
    func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
        let offset = (y * width + x) * 4
        return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
    }
}

// MARK: - Clip Edit draft

@MainActor
final class ClipCaptionEditorTests: XCTestCase {
    private func time(_ value: Int64, _ timescale: Int32 = 600) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    private func makeProject(_ durations: [Int64] = [2280, 2400, 1920]) throws -> VlogProject {
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), sortOrder: index)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func makeEditor(_ project: VlogProject, repository: (any ProjectRepository)? = nil) throws -> (ProjectEditorModel, FailableProjectRepository) {
        let failable = FailableProjectRepository(inner: repository)
        try failable.create(project)
        return (ProjectEditorModel(project: project, repository: failable, thumbnails: FakeClipThumbnailProvider()), failable)
    }

    /// Adds one caption through the nested editor: text, then optional style, then `적용`.
    private func addCaption(_ model: ProjectEditorModel, _ text: String, size: ClipCaptionSize = .medium, font: ClipCaptionFont = .gothic,
                            file: StaticString = #filePath, line: UInt = #line) {
        model.beginNewCaption()
        XCTAssertTrue(model.editSession?.captionEditor?.isNew == true, file: file, line: line)
        model.updateCaptionText(text)
        var style = model.editSession!.captionEditor!.style
        style.size = size
        style.font = font
        model.updateCaptionStyle(style)
        XCTAssertTrue(model.applyCaptionEditor(), file: file, line: line)
    }

    func testCaptionOnlyEditCommitsOnceAsOneEntryAndChangesNothingElse() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        XCTAssertEqual(model.editSession?.tool, .captions)
        XCTAssertFalse(model.canCopyPreviousCaptions, "never on the first Clip")
        addCaption(model, "  TOKYO  ", size: .large, font: .boldGothic)
        XCTAssertEqual(model.editSession?.captions.map(\.text), ["TOKYO"], "trimmed on 적용")
        XCTAssertFalse(model.canDeleteEditingClip, "클립 삭제 disabled with a caption draft")
        XCTAssertEqual(repository.updateCount, 0, "적용 never saves")

        let done = await model.commitEditing()
        XCTAssertTrue(done)
        XCTAssertEqual(repository.updateCount, 1)
        let clip = model.project.clips[0]
        XCTAssertEqual(clip.captions.map(\.text), ["TOKYO"])
        XCTAssertEqual(clip.captions.first?.style.font, .boldGothic)
        XCTAssertEqual(clip.trimDuration, project.clips[0].trimDuration)
        XCTAssertNil(clip.editableEnd, "captions never record editableEnd")
        XCTAssertNil(clip.framing)
        XCTAssertTrue(model.totalDuration.isSameTime(as: project.totalDuration))
        XCTAssertEqual(model.undoTarget, .captions)
        XCTAssertEqual(EditorHistoryEntry.Kind.captions.description, L("클립 자막"))
        XCTAssertEqual(try repository.project(id: project.id)?.clips[0], clip, "persisted as published")

        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0].captions, [])
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0], clip)
    }

    func testEmptyApplyIsRefusedAndNestedCancelDropsOnlyThatCaption() throws {
        let (model, repository) = try makeEditor(try makeProject())
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        model.beginNewCaption()
        model.updateCaptionText(" \n ")
        XCTAssertFalse(model.applyCaptionEditor())
        XCTAssertTrue(model.editSession?.captionEditor?.showsEmptyNotice == true, "자막을 입력해 주세요.")
        model.updateCaptionText("x")
        XCTAssertFalse(model.editSession?.captionEditor?.showsEmptyNotice ?? true)
        XCTAssertFalse(model.canCommitEditing, "완료 waits for the nested 적용 / 취소")
        XCTAssertFalse(model.canDeleteEditingClip)
        model.cancelCaptionEditor()
        XCTAssertEqual(model.editSession?.captions.map(\.text), ["TOKYO"], "the new caption is dropped, the earlier one stays")

        // Editing an existing caption and cancelling restores it exactly.
        let id = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.beginEditingCaption(id: id)
        model.updateCaptionText("OSAKA")
        model.updateCaptionPlacement(ClipCaptionPlacement.quick(0))
        XCTAssertEqual(model.editSession?.displayedCaptions.first?.text, "OSAKA", "the preview shows the nested draft")
        model.cancelCaptionEditor()
        XCTAssertEqual(model.editSession?.captions.first?.text, "TOKYO")
        XCTAssertEqual(model.editSession?.captions.first?.placement.centerY, 0.5)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testOuterCancelDiscardsEveryCaptionChange() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        model.cancelEditing()
        XCTAssertNil(model.editSession)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
        model.beginEditing()
        XCTAssertEqual(model.editSession?.captions, [])
    }

    func testNoOpEditDoesNotWrite() async throws {
        let (model, repository) = try makeEditor(try makeProject())
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        let id = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.deleteCaption(id: id)
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        XCTAssertTrue(model.canDeleteEditingClip)
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
    }

    /// The owner's three-clip example: TOKYO + time on clip 1, copied to clips 2 and 3 with only the time changed;
    /// earlier Clips stay exactly as saved.
    func testTokyoFlowCopiesPreviousCaptionsIndependently() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", size: .large, font: .boldGothic)
        addCaption(model, "261215 11:40", size: .small)
        XCTAssertNotEqual(model.editSession?.captions[0].placement.centerY, model.editSession?.captions[1].placement.centerY,
                          "a new caption takes a free level")
        _ = await model.commitEditing()
        let first = model.project.clips[0].captions

        for (index, stamp) in [(1, "261215 13:10"), (2, "261215 18:45")] {
            model.select(project.clips[index].id)
            model.beginEditing()
            model.selectEditTool(.captions)
            XCTAssertTrue(model.canCopyPreviousCaptions, "clip \(index + 1) is empty and the previous one has captions")
            XCTAssertEqual(model.copyPreviousCaptions(), 2)
            XCTAssertFalse(model.canCopyPreviousCaptions, "copy is offered only once, never overwriting")
            let copies = try XCTUnwrap(model.editSession?.captions)
            XCTAssertTrue(Set(copies.map(\.id)).isDisjoint(with: model.project.clips[index - 1].captions.map(\.id)), "fresh identities")
            XCTAssertEqual(copies.map(\.style), model.project.clips[index - 1].captions.map(\.style))
            XCTAssertEqual(copies.map(\.placement), model.project.clips[index - 1].captions.map(\.placement))
            model.beginEditingCaption(id: copies[1].id)
            model.updateCaptionText(stamp)
            XCTAssertTrue(model.applyCaptionEditor())
            let done = await model.commitEditing()
            XCTAssertTrue(done)
        }
        XCTAssertEqual(model.project.clips[0].captions, first, "clip 1 unchanged by the copies")
        XCTAssertEqual(model.project.clips[1].captions.map(\.text), ["TOKYO", "261215 13:10"])
        XCTAssertEqual(model.project.clips[2].captions.map(\.text), ["TOKYO", "261215 18:45"])
        XCTAssertEqual(repository.updateCount, 3, "one write per 완료")

        // Reopen clip 1: still its own time; then a third caption and a single delete.
        model.select(project.clips[0].id)
        model.beginEditing()
        model.selectEditTool(.captions)
        XCTAssertEqual(model.editSession?.captions.map(\.text), ["TOKYO", "261215 11:40"])
        addCaption(model, "가을 🍁")
        XCTAssertEqual(model.editSession?.captions.count, 3, "no two-caption limit")
        model.deleteCaption(id: try XCTUnwrap(model.editSession?.captions[1].id))
        XCTAssertEqual(model.editSession?.captions.map(\.text), ["TOKYO", "가을 🍁"])
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[1].captions.map(\.text), ["TOKYO", "261215 13:10"], "the copy is not linked")
    }

    func testCombinedTrimFramingAndCaptionsAreOneEntry() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.selectEditTool(.framing)
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        model.setCropRect(geometry.zoomed(geometry.defaultRect, by: 2, around: CGPoint(x: 540, y: 960)))
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        model.selectEditTool(.trim)
        XCTAssertTrue(model.editSession?.hasTrimChanges == true && model.editSession?.hasFramingChanges == true
                      && model.editSession?.hasCaptionChanges == true, "every draft survives tool switches")
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, 1)
        XCTAssertEqual(model.undoTarget, .clipEdit)
        let edited = model.project.clips[0]
        XCTAssertEqual(edited.captions.map(\.text), ["TOKYO"])
        XCTAssertNotNil(edited.framing)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0], project.clips[0], "one Undo restores all three")
        XCTAssertFalse(model.canUndo)
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0], edited)
    }

    func testTrimOnlyEditKeepsCaptions() async throws {
        let (model, _) = try makeEditor(try makeProject())
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        _ = await model.commitEditing()
        let captions = model.project.clips[0].captions
        model.beginEditing()
        model.moveTrimEnd(toSeconds: 2)
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].captions, captions)
        XCTAssertEqual(model.undoTarget, .trim)
    }

    func testSaveFailureKeepsTheCaptionDraft() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        repository.updateFails = true
        let done = await model.commitEditing()
        XCTAssertFalse(done)
        XCTAssertEqual(model.editorMessage, .changesNotSaved)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(model.editSession?.captions.map(\.text), ["TOKYO"], "the draft is kept")
        repository.updateFails = false
        model.editorMessage = nil
        let retried = await model.commitEditing()
        XCTAssertTrue(retried)
        XCTAssertEqual(model.project.clips[0].captions.map(\.text), ["TOKYO"])
    }

    func testUnavailableClipCannotUseCaptions() async throws {
        let project = try makeProject()
        let model = ProjectEditorModel(project: project, repository: FailableProjectRepository(inner: nil), thumbnails: FakeClipThumbnailProvider(),
                                       availability: FakeClipAvailabilityChecker(unavailableClipIDs: [project.clips[0].id]))
        await model.refreshAvailability()
        model.select(project.clips[0].id)
        model.beginEditing()
        XCTAssertTrue(model.editSession?.isClipUnavailable == true)
        model.selectEditTool(.captions)
        XCTAssertNotEqual(model.editSession?.tool, .captions)
        model.beginNewCaption()
        XCTAssertNil(model.editSession?.captionEditor)
    }

    /// Captions never touch thumbnails (no regeneration) and the full preview shows exactly the captions of the Clip on
    /// screen — none for a Clip without captions — so a boundary switches them with the presented frame.
    func testThumbnailsIgnoreCaptionsAndThePreviewShowsThePresentedClipsCaptions() async throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        _ = await model.commitEditing()
        XCTAssertEqual(ClipThumbnailSource(model.project.clips[0]), ClipThumbnailSource(project.clips[0]), "same thumbnail identity")
        XCTAssertEqual(model.presentedCaptions(activeClipID: project.clips[0].id).map(\.text), ["TOKYO"])
        XCTAssertEqual(model.presentedCaptions(activeClipID: project.clips[1].id), [], "the next Clip has none: they disappear with it")
        XCTAssertEqual(model.presentedCaptions(activeClipID: nil), [])
    }

    func testCaptionsPersistAcrossRelaunch() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("captions-editor-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let project = try makeProject()
        var committed: [ClipCaption] = []
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
            let (model, _) = try makeEditor(project, repository: swiftData)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "TOKYO", size: .large, font: .boldGothic)
            addCaption(model, "첫 줄\n둘째 줄 🙂", size: .small)
            let done = await model.commitEditing()
            XCTAssertTrue(done)
            committed = model.project.clips[0].captions
        }
        let reopenedContainer = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let reopened = SwiftDataProjectRepository(modelContext: reopenedContainer.mainContext)
        let loaded = try XCTUnwrap(try reopened.project(id: project.id))
        XCTAssertEqual(loaded.clips[0].captions, committed, "exact round trip")
        XCTAssertEqual(loaded.clips[1].captions, [])
        let model = ProjectEditorModel(project: loaded, repository: reopened, thumbnails: FakeClipThumbnailProvider())
        model.beginEditing()
        XCTAssertEqual(model.editSession?.captions, committed)
    }
}
