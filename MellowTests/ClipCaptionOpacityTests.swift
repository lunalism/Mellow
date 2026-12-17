import SwiftData
import SwiftUI
import UIKit
import XCTest
@testable import Mellow

/// ADR-056 Revision 2: per-caption opacity (`불투명도`, 10–100 %, default 100 %) — legacy-compatible versioned
/// metadata, whole-caption group compositing that never changes geometry, and the one Clip Edit draft (copy, nested and
/// outer cancel, save failure, Undo / Redo, combined edits, relaunch); plus the font picker's ink-centred samples.
@MainActor
final class ClipCaptionOpacityDomainTests: XCTestCase {
    private func caption(_ text: String = "TOKYO", opacity: Int = 100, stroke: ClipCaptionStrokeColor? = .black) -> ClipCaption {
        ClipCaption(text: text, style: ClipCaptionStyle(font: .boldGothic, color: .yellow, stroke: stroke, strokeWidth: .thick, size: .large,
                                                        opacity: opacity),
                    placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.3))
    }

    func testLegacyCaptionWithoutOpacityDecodesFullyOpaqueAndReencodesToTheSameBytes() throws {
        // A synthetic Revision 1 list in the stored format (sorted keys, version 1, no opacity field).
        let legacy = #"{"captions":[{"id":"00000000-0000-0000-0000-0000000000A1","placement":{"alignY":"centre","centerX":0.25,"centerY":0.5},"style":{"color":"white","font":"serif","size":"small","stroke":"black","strokeWidth":"thick"},"text":"TOKYO"}],"version":1}"#
        let decoded = try ClipCaptionsEnvelope.decode(Data(legacy.utf8))
        XCTAssertEqual(decoded.map(\.style.opacity), [100])
        XCTAssertEqual(ClipCaptionStyle.standard.opacity, 100, "a new caption is fully opaque")
        let reencoded = try XCTUnwrap(try ClipCaptionsEnvelope.encode(decoded))
        XCTAssertEqual(String(decoding: reencoded, as: UTF8.self), legacy, "fully opaque lists keep the exact version 1 bytes")
    }

    func testOpacityRoundTripsAndOnlyThenWritesVersionTwo() throws {
        for value in [10, 30, 60, 99] {
            let list = [caption(opacity: value), caption("261215 11:40")]
            let data = try XCTUnwrap(try ClipCaptionsEnvelope.encode(list))
            let json = String(decoding: data, as: UTF8.self)
            XCTAssertTrue(json.contains("\"version\":2") && json.contains("\"opacity\":\(value)"), json)
            XCTAssertEqual(json.components(separatedBy: "\"opacity\"").count - 1, 1, "only the faded caption carries the field")
            XCTAssertEqual(try ClipCaptionsEnvelope.decode(data), list, "exact round trip at \(value) %")
        }
    }

    func testInvalidOrMisversionedOpacityIsRejectedNeverClamped() throws {
        let good = String(decoding: try XCTUnwrap(try ClipCaptionsEnvelope.encode([caption(opacity: 40)])), as: UTF8.self)
        for bad in ["5", "0", "101", "-20"] {
            let data = Data(good.replacingOccurrences(of: "\"opacity\":40", with: "\"opacity\":\(bad)").utf8)
            XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(data), bad) {
                XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .invalidContent)
            }
        }
        let fractional = Data(good.replacingOccurrences(of: "\"opacity\":40", with: "\"opacity\":40.5").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(fractional)) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unreadable) }
        let versionOne = Data(good.replacingOccurrences(of: "\"version\":2", with: "\"version\":1").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(versionOne), "version 1 never carried opacity") {
            XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .invalidContent)
        }
        let future = Data(good.replacingOccurrences(of: "\"version\":2", with: "\"version\":4").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(future)) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unsupportedVersion(4)) }
    }

    func testOpacityIsPerCaptionAndSurvivesCopyAndStyleEdits() {
        let faded = caption(opacity: 35), solid = caption("261215 11:40")
        XCTAssertNotEqual(faded.style, solid.with(text: "TOKYO").style, "opacity is part of the caption's look")
        let copy = faded.copiedWithNewIdentity()
        XCTAssertNotEqual(copy.id, faded.id)
        XCTAssertEqual(copy.style.opacity, 35, "a copy keeps its opacity")
        XCTAssertEqual(faded.with(text: "OSAKA").style.opacity, 35)
        XCTAssertEqual(ClipCaptionOpacity.clamped(4), 10)
        XCTAssertEqual(ClipCaptionOpacity.clamped(57.4), 57)
        XCTAssertEqual(ClipCaptionOpacity.clamped(250), 100)
        XCTAssertEqual(ClipCaptionOpacity.clamped(.nan), 100)
    }

    func testAssistiveAdjustmentStepsByTensWithinRange() {
        XCTAssertEqual(CaptionOpacityControl.stepped(100, up: false), 90)
        XCTAssertEqual(CaptionOpacityControl.stepped(65, up: false), 60)
        XCTAssertEqual(CaptionOpacityControl.stepped(65, up: true), 70)
        XCTAssertEqual(CaptionOpacityControl.stepped(10, up: false), 10)
        XCTAssertEqual(CaptionOpacityControl.stepped(95, up: true), 100)
        XCTAssertEqual(CaptionOpacityControl.stepped(100, up: true), 100)
        XCTAssertEqual(CaptionOpacityControl.percent(37), "37%")
    }
}

// MARK: - Rendering

@MainActor
final class ClipCaptionOpacityRenderingTests: XCTestCase {
    private let size = CGSize(width: 360, height: 640)

    private func layout(_ text: String, opacity: Int, stroke: ClipCaptionStrokeColor? = .black, font: ClipCaptionFont = .boldGothic,
                        id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!) -> ClipCaptionLayout {
        ClipCaptionLayout(caption: ClipCaption(id: id, text: text,
                                               style: ClipCaptionStyle(font: font, color: .yellow, stroke: stroke, strokeWidth: .thick, size: .large,
                                                                       opacity: opacity),
                                               placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.4, alignX: .centre, alignY: nil)),
                          frameSize: size)
    }

    private func render(_ layouts: [ClipCaptionLayout], background: UIColor) throws -> CaptionTestPixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            background.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for layout in layouts { layout.draw(in: context.cgContext) }
        }
        return try XCTUnwrap(CaptionTestPixels(try XCTUnwrap(image.cgImage)))
    }

    /// Group compositing: the faded caption equals the opaque caption laid over the background at that opacity, pixel by
    /// pixel — fill, thick outline (where fill and outline overlap the outline never shows through), emoji and both
    /// scripts' faces together — on light and dark backgrounds. Per-part opacity would darken the overlap instead.
    func testOpacityFadesTheWholeCaptionAsOneGroup() throws {
        let text = "도쿄 東京 TOKYO 🙂"
        for background in [UIColor(red: 0, green: 0, blue: 1, alpha: 1), UIColor(white: 0.92, alpha: 1)] {
            let opaque = try render([layout(text, opacity: 100)], background: background)
            let plain = try render([], background: background)
            for value in [10, 30, 60] {
                let faded = try render([layout(text, opacity: value)], background: background)
                let a = Double(value) / 100
                var worst = 0, changed = 0
                for y in 0..<Int(size.height) {
                    for x in 0..<Int(size.width) {
                        let o = opaque.pixel(x, y), p = plain.pixel(x, y), f = faded.pixel(x, y)
                        if o != p { changed += 1 }
                        let expected = [(o.0, p.0), (o.1, p.1), (o.2, p.2)].map { Int((Double($0.1) * (1 - a) + Double($0.0) * a).rounded()) }
                        worst = max(worst, abs(f.0 - expected[0]), abs(f.1 - expected[1]), abs(f.2 - expected[2]))
                    }
                }
                XCTAssertGreaterThan(changed, 1000, "the caption is drawn")
                XCTAssertLessThanOrEqual(worst, 3, "\(value) %: one group blend (worst channel error \(worst))")
            }
        }
    }

    func testFullOpacityIsTheUnchangedRevisionOneOutput() throws {
        let background = UIColor(red: 0.2, green: 0.5, blue: 0.3, alpha: 1)
        let legacy = try XCTUnwrap(try ClipCaptionsEnvelope.decode(Data(#"{"captions":[{"id":"00000000-0000-0000-0000-000000000001","placement":{"alignX":"centre","centerX":0.5,"centerY":0.4},"style":{"color":"yellow","font":"boldGothic","size":"large","stroke":"black","strokeWidth":"thick"},"text":"TOKYO 🙂"}],"version":1}"#.utf8))).first
        let decoded = ClipCaptionLayout(caption: legacy!, frameSize: size)
        XCTAssertEqual(try render([decoded], background: background).bytes, try render([layout("TOKYO 🙂", opacity: 100)], background: background).bytes)
        for stroke in [ClipCaptionStrokeColor.black, nil] {
            let shadowed = try render([layout("TOKYO", opacity: 50, stroke: stroke)], background: background)
            XCTAssertNotEqual(shadowed.bytes, try render([layout("TOKYO", opacity: 100, stroke: stroke)], background: background).bytes)
        }
    }

    /// Opacity is paint only: box, lines, faces, wrapping, centre, snapping targets and the touch rectangle are the
    /// same at every value, and the shaped lines are reused (no re-measurement while the slider moves).
    func testOpacityNeverChangesGeometryOrReshapes() {
        let reference = layout("도쿄에서의 하루 A day in Tokyo 東京での一日", opacity: 100, font: .rounded)
        for value in [10, 30, 60, 99] {
            let other = layout("도쿄에서의 하루 A day in Tokyo 東京での一日", opacity: value, font: .rounded)
            XCTAssertEqual(other.boxRect, reference.boxRect)
            XCTAssertEqual(other.center, reference.center)
            XCTAssertEqual(other.lines.count, reference.lines.count)
            XCTAssertEqual(other.shapedRuns, reference.shapedRuns)
            XCTAssertEqual(ClipCaptionOverlay.touchRect(other.boxRect), ClipCaptionOverlay.touchRect(reference.boxRect), "hit target at \(value) %")
            XCTAssertTrue(other.lines[0].line === reference.lines[0].line, "shape reused, not re-measured")
            let snapped = ClipCaptionAlignment.placement(dragging: other, to: CGPoint(x: 181, y: 322), held: other.caption.placement)
            XCTAssertEqual(snapped, ClipCaptionAlignment.placement(dragging: reference, to: CGPoint(x: 181, y: 322), held: reference.caption.placement))
        }
    }

    func testTwoCaptionsFadeIndependently() throws {
        let background = UIColor(red: 0, green: 0, blue: 1, alpha: 1)
        let top = layout("TOKYO", opacity: 30, id: UUID())
        let bottom = ClipCaptionLayout(caption: top.caption.copiedWithNewIdentity().with(
            style: { var s = top.caption.style; s.opacity = 100; return s }(),
            placement: ClipCaptionPlacement(centerX: 0.5, centerY: 0.75)), frameSize: size)
        let image = try render([top, bottom], background: background)
        func brightest(_ rect: CGRect) -> Int {
            var best = 0
            for y in Int(rect.minY)..<Int(rect.maxY) { for x in Int(rect.minX)..<Int(rect.maxX) { best = max(best, image.pixel(x, y).0) } }
            return best
        }
        XCTAssertGreaterThan(brightest(bottom.boxRect), 240, "the opaque caption keeps full yellow")
        let faint = brightest(top.boxRect)
        XCTAssertTrue((60...95).contains(faint), "the 30 % caption is faint yellow over blue (red \(faint))")
    }
}

// MARK: - Font picker samples

@MainActor
final class CaptionFontSampleAlignmentTests: XCTestCase {
    /// Every face's sample sits centred on its ink in the fixed sample area (Dongle's tall line box no longer pushes it,
    /// and with it the label below, down), for Hangul, Latin, Kana and mixed samples.
    func testSamplesOfAllFiveFacesShareOneVisualCentre() throws {
        let area = CGSize(width: 64, height: CaptionStyleOptions.fontSampleHeight)
        for sample in ["가", "도쿄", "Aa", "あ", "가A"] {
            var centres: [ClipCaptionFont: Double] = [:]
            for font in ClipCaptionFont.allCases {
                let renderer = ImageRenderer(content: CaptionInkSample(text: sample, font: font, size: 20, color: .white)
                    .frame(width: area.width, height: area.height)
                    .background(Color.black))
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.cgImage)
                let pixels = try XCTUnwrap(CaptionTestPixels(image))
                var top = Int.max, bottom = Int.min, left = Int.max, right = Int.min
                for y in 0..<pixels.height {
                    for x in 0..<pixels.width where pixels.pixel(x, y).0 > 90 {
                        top = min(top, y); bottom = max(bottom, y); left = min(left, x); right = max(right, x)
                    }
                }
                XCTAssertLessThan(top, bottom, "\(font) draws \(sample)")
                XCTAssertGreaterThan(top, 0, "\(font) \(sample): not clipped at the top")
                XCTAssertLessThan(bottom, pixels.height - 1, "\(font) \(sample): not clipped at the bottom")
                XCTAssertGreaterThan(left, 0, "\(font) \(sample): fits the width")
                XCTAssertLessThan(right, pixels.width - 1)
                centres[font] = Double(top + bottom) / 2 / Double(renderer.scale)
            }
            for (font, centre) in centres {
                XCTAssertEqual(centre, Double(area.height) / 2, accuracy: 1.5, "\(font) \(sample) ink centre")
            }
        }
    }
}

// MARK: - Clip Edit draft

@MainActor
final class ClipCaptionOpacityEditorTests: XCTestCase {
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

    private func addCaption(_ model: ProjectEditorModel, _ text: String, opacity: Int? = nil, file: StaticString = #filePath, line: UInt = #line) {
        model.beginNewCaption()
        XCTAssertEqual(model.editSession?.captionEditor?.style.opacity, 100, "a new caption starts fully opaque", file: file, line: line)
        model.updateCaptionText(text)
        if let opacity { model.updateCaptionOpacity(opacity) }
        XCTAssertTrue(model.applyCaptionEditor(), file: file, line: line)
    }

    func testLiveSliderUpdatesClampAndKeepAcrossTabsAndTools() throws {
        let (model, _) = try makeEditor(try makeProject())
        model.beginEditing()
        model.selectEditTool(.captions)
        model.beginNewCaption()
        model.updateCaptionText("TOKYO")
        model.selectCaptionCategory(.color)
        model.setCaptionOpacityAdjusting(true)
        XCTAssertTrue(model.editSession?.captionEditor?.isAdjustingOpacity == true)
        for value in stride(from: 100, through: 10, by: -7) {
            model.updateCaptionOpacity(value)
            XCTAssertEqual(model.editSession?.displayedCaptions.first?.style.opacity, value, "the preview follows the drag")
        }
        model.updateCaptionOpacity(3)
        XCTAssertEqual(model.editSession?.captionEditor?.style.opacity, 10, "never below 10 %")
        model.updateCaptionOpacity(140)
        XCTAssertEqual(model.editSession?.captionEditor?.style.opacity, 100)
        model.updateCaptionOpacity(42)
        model.setCaptionOpacityAdjusting(false)
        XCTAssertFalse(model.editSession?.captionEditor?.isAdjustingOpacity ?? true)
        model.selectCaptionCategory(.stroke)
        model.selectCaptionCategory(.size)
        XCTAssertEqual(model.editSession?.captionEditor?.style.opacity, 42, "style tabs keep it")
        XCTAssertTrue(model.applyCaptionEditor())
        model.selectEditTool(.trim)
        model.selectEditTool(.framing)
        model.selectEditTool(.captions)
        XCTAssertEqual(model.editSession?.captions.first?.style.opacity, 42, "tool switches keep it")
    }

    func testOpacityOnlyEditIsOneEntryWithUndoRedoAndReturningIsNoOp() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        addCaption(model, "261215 11:40", opacity: 60)
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.opacity), [100, 60], "independent per caption")
        let saved = model.project.clips[0]
        XCTAssertEqual(repository.updateCount, 1)

        // Opacity only: an edit, one write, one `클립 자막` entry.
        model.beginEditing()
        model.selectEditTool(.captions)
        let first = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.beginEditingCaption(id: first)
        model.updateCaptionOpacity(30)
        XCTAssertTrue(model.applyCaptionEditor())
        XCTAssertTrue(model.editSession?.hasCaptionChanges == true)
        XCTAssertFalse(model.canDeleteEditingClip, "a changed opacity is a draft")
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, 2)
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.opacity), [30, 60])
        XCTAssertEqual(model.undoTarget, .captions)
        XCTAssertEqual(model.project.clips[0].trimDuration, saved.trimDuration)
        XCTAssertNil(model.project.clips[0].editableEnd)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0], saved)
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.opacity), [30, 60])

        // Moving it away and back to the saved value is no change: no write, no entry.
        let writes = repository.updateCount
        model.beginEditing()
        model.selectEditTool(.captions)
        model.beginEditingCaption(id: first)
        model.updateCaptionOpacity(75)
        model.updateCaptionOpacity(30)
        XCTAssertTrue(model.applyCaptionEditor())
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, writes, "returning to the saved value writes nothing")
        XCTAssertEqual(model.undoTarget, .captions, "and adds no history entry")
    }

    func testNestedAndOuterCancelDiscardOpacity() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", opacity: 55)
        let id = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.beginEditingCaption(id: id)
        model.updateCaptionOpacity(12)
        model.cancelCaptionEditor()
        XCTAssertEqual(model.editSession?.captions.first?.style.opacity, 55, "nested 취소 restores the caption's opacity")
        model.cancelEditing()
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testCopyKeepsOpacityWithFreshIdentities() async throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", opacity: 40)
        addCaption(model, "261215 11:40", opacity: 85)
        _ = await model.commitEditing()
        model.select(project.clips[1].id)
        model.beginEditing()
        model.selectEditTool(.captions)
        XCTAssertEqual(model.copyPreviousCaptions(), 2)
        let copies = try XCTUnwrap(model.editSession?.captions)
        XCTAssertEqual(copies.map(\.style.opacity), [40, 85])
        XCTAssertTrue(Set(copies.map(\.id)).isDisjoint(with: model.project.clips[0].captions.map(\.id)))
        model.beginEditingCaption(id: copies[0].id)
        model.updateCaptionOpacity(100)
        XCTAssertTrue(model.applyCaptionEditor())
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.opacity), [40, 85], "the source is not linked")
        XCTAssertEqual(model.project.clips[1].captions.map(\.style.opacity), [100, 85])
    }

    func testSaveFailureKeepsOpacityAndCombinedEditIsOneEntry() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.selectEditTool(.framing)
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        model.setCropRect(geometry.zoomed(geometry.defaultRect, by: 2, around: CGPoint(x: 540, y: 960)))
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", opacity: 25)
        repository.updateFails = true
        let failed = await model.commitEditing()
        XCTAssertFalse(failed)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(model.editSession?.captions.first?.style.opacity, 25, "the draft keeps the opacity")
        repository.updateFails = false
        model.editorMessage = nil
        let done = await model.commitEditing()
        XCTAssertTrue(done)
        let edited = model.project.clips[0]
        XCTAssertEqual(edited.captions.first?.style.opacity, 25)
        XCTAssertNotNil(edited.framing)
        XCTAssertEqual(model.undoTarget, .clipEdit)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0], project.clips[0], "one Undo restores trim, framing and the faded caption")
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0], edited)
    }

    func testOpacityPersistsAcrossRelaunchAndOpeningDoesNotRewriteLegacyData() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("caption-opacity-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let project = try makeProject()
        var committed: [ClipCaption] = []
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
            let (model, _) = try makeEditor(project, repository: swiftData)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "TOKYO", opacity: 37)
            addCaption(model, "도쿄 🙂")
            _ = await model.commitEditing()
            committed = model.project.clips[0].captions
            // Clip 2 gets fully opaque captions only: stored as version 1.
            model.select(project.clips[1].id)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "OSAKA")
            _ = await model.commitEditing()
        }
        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let rows = try container.mainContext.fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }
        let stored = rows.map(\.captionsData)
        XCTAssertTrue(String(decoding: try XCTUnwrap(stored[0]), as: UTF8.self).contains("\"version\":2"))
        XCTAssertTrue(String(decoding: try XCTUnwrap(stored[1]), as: UTF8.self).contains("\"version\":1"))
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        let loaded = try XCTUnwrap(try repository.project(id: project.id))
        XCTAssertEqual(loaded.clips[0].captions, committed)
        let model = ProjectEditorModel(project: loaded, repository: repository, thumbnails: FakeClipThumbnailProvider())
        model.beginEditing()
        model.selectEditTool(.captions)
        model.cancelEditing()
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }.map(\.captionsData),
                       stored, "opening and cancelling rewrites nothing")
    }
}
