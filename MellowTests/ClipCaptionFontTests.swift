import CoreText
import UIKit
import XCTest
@testable import Mellow

/// ADR-056 Revision 1: the bundled caption faces. These tests read the faces Core Text actually shaped (not the
/// selected enum) and render real pixels.
final class ClipCaptionFontTests: XCTestCase {
    private let frame = CGSize(width: 1080, height: 1920)
    private let fonts = ClipCaptionFont.allCases

    /// Synthetic owner-approved cases: text, badge, and substrings with the face group that must draw them.
    private struct Case {
        let text: String
        let badge: ClipCaptionTypography.Badge
        let runs: [(String, ClipCaptionTypography.Group)]
    }

    private let cases: [Case] = [
        Case(text: "도쿄", badge: .hangul, runs: [("도쿄", .koreanLatin)]),
        Case(text: "토쿄", badge: .hangul, runs: [("토쿄", .koreanLatin)]),
        Case(text: "도쿄에서의 하루", badge: .hangul, runs: [("도쿄에서의", .koreanLatin), ("하루", .koreanLatin)]),
        Case(text: "TOKYO", badge: .latin, runs: [("TOKYO", .koreanLatin)]),
        Case(text: "A day in Tokyo", badge: .latin, runs: [("Tokyo", .koreanLatin)]),
        Case(text: "とうきょう", badge: .japanese, runs: [("とうきょう", .japanese)]),
        Case(text: "東京", badge: .japanese, runs: [("東京", .japanese)]),
        Case(text: "東京での一日", badge: .japanese, runs: [("東京での一日", .japanese)]),
        Case(text: "コーヒー", badge: .japanese, runs: [("コーヒー", .japanese)]),
        Case(text: "17:05", badge: .digits, runs: [("17", .koreanLatin), ("05", .koreanLatin)]),
        Case(text: "261215 11:40", badge: .digits, runs: [("261215", .koreanLatin), ("11", .koreanLatin), ("40", .koreanLatin)]),
        Case(text: "도쿄 東京 TOKYO 17:05", badge: .hangul,
             runs: [("도쿄", .koreanLatin), ("東京", .japanese), ("TOKYO", .koreanLatin), ("17", .koreanLatin)]),
        Case(text: "… 17:05 東京での一日", badge: .japanese, runs: [("東京での一日", .japanese), ("05", .koreanLatin)]),
        Case(text: "📷 TOKYO 도쿄 とうきょう", badge: .latin,
             runs: [("TOKYO", .koreanLatin), ("도쿄", .koreanLatin), ("とうきょう", .japanese)]),
        Case(text: "벚꽃 · 鎌倉\nがっこう", badge: .hangul, runs: [("벚꽃", .koreanLatin), ("鎌倉", .japanese), ("がっこう", .japanese)]),
        Case(text: "🌸👨‍👩‍👧‍👦", badge: .latin, runs: []),
        Case(text: "ゕゖ とうきょう", badge: .japanese, runs: [("とうきょう", .japanese)]),
        Case(text: "か\u{3099}っこう", badge: .japanese, runs: []),
        Case(text: "\u{1103}\u{1169}\u{110F}\u{116D}", badge: .hangul, runs: []),
    ]

    private func caption(_ text: String, _ font: ClipCaptionFont, stroke: ClipCaptionStrokeColor? = .black,
                         width: ClipCaptionStrokeWidth = .thin, size: ClipCaptionSize = .medium) -> ClipCaption {
        ClipCaption(text: text, style: ClipCaptionStyle(font: font, color: .white, stroke: stroke, strokeWidth: width, size: size))
    }

    /// Every expected substring is drawn only by the expected face (Core Text may split it into several runs).
    private func mismatches(faces: ClipCaptionTypefaces) -> [String] {
        var problems: [String] = []
        for font in fonts {
            let typeface = faces[font], approved = ClipCaptionTypefaces.approved[font]
            for item in cases {
                let layout = ClipCaptionLayout(caption: caption(item.text, font), frameSize: frame, faces: faces)
                let shaped = layout.shapedRuns
                for (substring, group) in item.runs {
                    let range = (item.text as NSString).range(of: substring)
                    let expected = group == .japanese ? approved.japanese : approved.koreanLatin
                    var covered = 0
                    for run in shaped {
                        let overlap = NSIntersectionRange(run.range, range)
                        guard overlap.length > 0 else { continue }
                        covered += overlap.length
                        if run.postScriptName != expected {
                            problems.append("\(font.rawValue) “\(substring)”: \(run.postScriptName) ≠ \(expected)")
                        }
                    }
                    if covered != range.length { problems.append("\(font.rawValue) “\(substring)”: not fully shaped") }
                }
                _ = typeface
            }
        }
        return problems
    }

    // MARK: Registration and distribution

    func testAllTenFacesAreRegisteredFromTheAppBundle() {
        let names = fonts.flatMap { [ClipCaptionTypefaces.approved[$0].koreanLatin, ClipCaptionTypefaces.approved[$0].japanese] }
        XCTAssertEqual(Set(names).count, 10)
        for name in names {
            XCTAssertTrue(ClipCaptionTypography.isRegistered(name), "\(name) must resolve to itself, not a substitute")
            XCTAssertNotNil(UIFont(name: name, size: 20), name)
        }
    }

    func testTheOriginalFontFilesAndTheirOFLNoticesShipInTheBundle() throws {
        let root = try XCTUnwrap(Bundle.main.url(forResource: "CaptionFonts", withExtension: nil))
        let families = ["dongle", "gothica1", "nanummyeongjo", "nanumpenscript", "zenkakugothicnew", "zenkurenaido",
                        "zenmarugothic", "zenoldmincho"]
        for family in families {
            let notice = try String(contentsOf: root.appending(path: "\(family)/OFL.txt"), encoding: .utf8)
            XCTAssertTrue(notice.contains("SIL OPEN FONT LICENSE"), family)
            XCTAssertTrue(notice.contains("Copyright"), family)
        }
        let plist = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "UIAppFonts") as? [String])
        XCTAssertEqual(plist.count, 10)
        for path in plist {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: path).path), path)
        }
    }

    // MARK: Shaped faces

    /// The owner's 19 cases × the five styles: each script is drawn by its paired face, in mixed lines too.
    func testEverySampleIsShapedWithItsPairedFaceInAllFiveStyles() {
        XCTAssertEqual(mismatches(faces: .approved), [])
    }

    /// Negative control: a deliberately wrong mapping (the Korean face for Japanese) must be caught.
    func testAMissingJapaneseMappingFailsTheShapingCheck() {
        let approved = ClipCaptionTypefaces.approved
        let broken = ClipCaptionTypeface(koreanLatin: approved.serif.koreanLatin, japanese: approved.serif.koreanLatin,
                                         koreanScale: 1, latinScale: 1, japaneseScale: 1)
        let faces = ClipCaptionTypefaces(gothic: approved.gothic, rounded: approved.rounded, serif: broken,
                                         handwriting: approved.handwriting, boldGothic: approved.boldGothic)
        let problems = mismatches(faces: faces)
        XCTAssertFalse(problems.isEmpty)
        XCTAssertTrue(problems.allSatisfy { $0.hasPrefix("serif") }, "only the broken style fails")
        XCTAssertTrue(problems.contains { $0.contains("東京") })
    }

    func testTheBadgeFollowsTheFirstSupportedLetter() {
        for item in cases {
            XCTAssertEqual(ClipCaptionTypography.badge(for: item.text), item.badge, item.text)
        }
        XCTAssertEqual(ClipCaptionTypography.badge(for: "…!"), .latin, "no letter, no digit")
        XCTAssertEqual(ClipCaptionTypography.badge(for: "Привет"), .latin, "unsupported letters are skipped")
    }

    /// Runs never split a grapheme cluster: emoji sequences, decomposed dakuten and conjoining Hangul stay whole.
    func testShapedRunsKeepWholeGraphemeClusters() {
        for font in fonts {
            for item in cases {
                let text = item.text as NSString
                for run in ClipCaptionLayout(caption: caption(item.text, font), frameSize: frame).shapedRuns {
                    for boundary in [run.range.location, NSMaxRange(run.range)] where boundary < text.length {
                        XCTAssertEqual(text.rangeOfComposedCharacterSequence(at: boundary).location, boundary,
                                       "\(font.rawValue) “\(item.text)” split at \(boundary)")
                    }
                }
            }
        }
    }

    /// Kana the Japanese face lacks (ゕ ゖ) fall back locally to a real system face; the rest stays in the face.
    func testRareKanaFallBackLocally() {
        let text = "ゕゖ とうきょう"
        let runs = ClipCaptionLayout(caption: caption(text, .gothic), frameSize: frame).shapedRuns
        let rare = runs.filter { NSIntersectionRange($0.range, NSRange(location: 0, length: 2)).length > 0 }
        XCTAssertFalse(rare.isEmpty)
        XCTAssertTrue(rare.allSatisfy { $0.postScriptName != "LastResort" && !$0.postScriptName.isEmpty })
        XCTAssertTrue(runs.filter { $0.range.location >= 3 }.allSatisfy { $0.postScriptName == "ZenKakuGothicNew-Medium" })
    }

    /// Decomposed input is stored, encoded and decoded scalar for scalar (no normalization anywhere).
    func testDecomposedInputScalarsArePreserved() throws {
        for text in ["か\u{3099}っこう", "\u{1103}\u{1169}\u{110F}\u{116D}"] {
            let original = caption(text, .handwriting)
            XCTAssertEqual(ClipCaptionPolicy.normalizedText(text).map { Array($0.unicodeScalars) }, Array(text.unicodeScalars))
            let data = try XCTUnwrap(ClipCaptionsEnvelope.encode([original]))
            let decoded = try ClipCaptionsEnvelope.decode(data)
            XCTAssertEqual(decoded.map { Array($0.text.unicodeScalars) }, [Array(text.unicodeScalars)])
        }
    }

    // MARK: Rendered output

    private func render(_ text: String, _ font: ClipCaptionFont, stroke: ClipCaptionStrokeColor? = nil) -> [UInt8] {
        let size = CGSize(width: 270, height: 480)
        let layout = ClipCaptionLayout(caption: caption(text, font, stroke: stroke), frameSize: size)
        var pixels = [UInt8](repeating: 0, count: Int(size.width * size.height) * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                    bytesPerRow: Int(size.width) * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
            layout.draw(in: context)
        }
        return pixels
    }

    /// The device finding: Hangul and Japanese looked the same in every style. Now each script renders differently
    /// in each of the five styles (real pixels).
    func testEachScriptRendersDifferentlyInEveryStyle() {
        for sample in ["도쿄에서의 하루", "とうきょう", "東京", "TOKYO", "261215 11:40"] {
            let images = fonts.map { render(sample, $0) }
            for i in images.indices {
                XCTAssertTrue(images[i].contains { $0 > 0 }, "\(fonts[i].rawValue) “\(sample)” drew nothing")
                for j in images.indices where j > i {
                    XCTAssertNotEqual(images[i], images[j], "“\(sample)”: \(fonts[i].rawValue) = \(fonts[j].rawValue)")
                }
            }
        }
    }

    /// Optical sizing keeps the styles' ink comparable: no face is drawn tiny or huge next to the default.
    func testOpticalScalesKeepInkHeightsComparable() {
        for sample in ["도쿄", "TOKYO", "とうきょう"] {
            let reference = inkHeight(sample, .gothic)
            for font in fonts {
                let ratio = inkHeight(sample, font) / reference
                XCTAssertGreaterThan(ratio, 0.7, "\(font.rawValue) “\(sample)” \(ratio)")
                XCTAssertLessThan(ratio, 1.4, "\(font.rawValue) “\(sample)” \(ratio)")
            }
        }
    }

    private func inkHeight(_ text: String, _ font: ClipCaptionFont) -> CGFloat {
        ClipCaptionLayout(caption: caption(text, font, stroke: nil), frameSize: frame).lines
            .map { $0.outline.boundingBox.height }.max() ?? 0
    }

    /// One baseline per line: a mixed Hangul / kana / Han / Latin line stays a single line in every style.
    func testAMixedLineSharesOneBaseline() {
        for font in fonts {
            let layout = ClipCaptionLayout(caption: caption("도쿄 東京 TOKYO 17:05", font, size: .small), frameSize: frame)
            XCTAssertEqual(layout.lines.count, 1, font.rawValue)
            let faces = Set(layout.shapedRuns.map(\.postScriptName))
            XCTAssertEqual(faces, [ClipCaptionTypefaces.approved[font].koreanLatin, ClipCaptionTypefaces.approved[font].japanese])
        }
    }

    /// The thick outline never leaves the caption box (no clipping by the box, guides or touch target).
    func testThickOutlinesStayInsideTheBox() {
        for font in fonts {
            for text in ["도쿄에서의 하루", "東京での一日", "Tokyo gq", "벚꽃 · 鎌倉\nがっこう"] {
                let layout = ClipCaptionLayout(caption: caption(text, font, stroke: .black, width: .thick, size: .large), frameSize: frame)
                let s = layout.typesetScale
                let box = CGRect(x: -layout.boxHalfWidth, y: -layout.boxHalfHeight, width: 2 * layout.boxHalfWidth, height: 2 * layout.boxHalfHeight)
                for line in layout.lines {
                    let ink = line.outline.boundingBox.insetBy(dx: -layout.strokeWidth / s / 2, dy: -layout.strokeWidth / s / 2)
                    let scaled = ink.applying(CGAffineTransform(scaleX: s, y: s))
                    XCTAssertTrue(box.insetBy(dx: -0.5, dy: -0.5).contains(scaled), "\(font.rawValue) “\(text)”")
                }
            }
        }
    }

    /// Guides still meet on both axes with the new faces: an edge on the centreline, then the centre.
    func testGuidesStillSnapWithTheNewFaces() {
        for font in fonts {
            // Short enough that its edge can sit on the centreline inside the frame.
            let layout = ClipCaptionLayout(caption: caption("도쿄 東京", font), frameSize: CGSize(width: 390, height: 693))
            let edge = 0.5 * 390 + layout.boxHalfWidth
            let snapped = ClipCaptionAlignment.placement(dragging: layout, to: CGPoint(x: edge + 1, y: 0.5 * 693 - 1), held: .centre)
            XCTAssertEqual(snapped.alignX, .start, font.rawValue)
            XCTAssertEqual(snapped.alignY, .centre, font.rawValue)
            let moved = ClipCaption(id: layout.caption.id, text: layout.caption.text, style: layout.caption.style, placement: snapped)
            let placed = ClipCaptionLayout(caption: moved, frameSize: CGSize(width: 390, height: 693))
            XCTAssertEqual(placed.boxRect.minX, 195, accuracy: 0.01, "the left edge sits on the vertical centreline")
        }
    }

    /// Playback and dragging reuse the shaped text: the same text, style and size give the same Core Text lines.
    func testLayoutsReuseShapedTextAcrossFramesAndMoves() {
        let first = caption("東京での一日", .rounded)
        let a = ClipCaptionLayout(caption: first, frameSize: frame)
        let b = ClipCaptionLayout(caption: first, frameSize: frame)
        let moved = ClipCaption(id: first.id, text: first.text, style: first.style,
                                placement: ClipCaptionPlacement(centerX: 0.3, centerY: 0.7, alignX: nil, alignY: nil))
        let c = ClipCaptionLayout(caption: moved, frameSize: frame)
        XCTAssertTrue(a.lines[0].line === b.lines[0].line)
        XCTAssertTrue(a.lines[0].line === c.lines[0].line, "a move reuses the shape")
        XCTAssertNotEqual(a.center, c.center)
    }
}
