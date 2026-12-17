import CoreGraphics
import CoreText
import SwiftData
import UIKit
import XCTest
@testable import Mellow

// ADR-056 Revision 4: the continuous `글자 크기` slider (0…1000; marks 작게 0, 보통 280, 크게 580, 최대 1000).

private func sizedCaption(_ text: String = "TOKYO", font: ClipCaptionFont = .boldGothic, size: ClipCaptionSize = .medium,
                          stroke: ClipCaptionStrokeColor? = .black, width: ClipCaptionStrokeWidth = .thick,
                          color: ClipCaptionColor = .white, opacity: Int = 100,
                          placement: ClipCaptionPlacement = .centre) -> ClipCaption {
    ClipCaption(text: text, style: ClipCaptionStyle(font: font, color: color, stroke: stroke, strokeWidth: width, size: size, opacity: opacity),
                placement: placement)
}

private let outputFrame = CGSize(width: 1080, height: 1920)

// MARK: - Domain and storage

final class ClipCaptionSizeDomainTests: XCTestCase {
    func testLevelsClampAndPresetsKeepTheirMarksAndKeys() {
        XCTAssertEqual(ClipCaptionSize(level: -40).level, 0)
        XCTAssertEqual(ClipCaptionSize(level: 4000).level, 1000)
        XCTAssertEqual(ClipCaptionSize.marks.map(\.level), [0, 280, 580, 1000])
        XCTAssertEqual(ClipCaptionSize.small.preset, .small)
        XCTAssertEqual(ClipCaptionSize.medium.preset, .medium)
        XCTAssertEqual(ClipCaptionSize.large.preset, .large)
        XCTAssertNil(ClipCaptionSize.maximum.preset)
        XCTAssertNil(ClipCaptionSize(level: 281).preset)
        XCTAssertTrue(ClipCaptionSize.maximum.isMaximum)
        XCTAssertEqual(ClipCaptionStyle.standard.size, .medium, "new captions start at 보통")
    }

    func testPresetListsKeepTheEarlierBytesAndOnlySliderLevelsWriteVersionThree() throws {
        // A synthetic version 1 list as Revision 1 wrote it: decoded unchanged and re-encoded to the same bytes.
        let legacy = #"{"captions":[{"id":"00000000-0000-0000-0000-0000000000B1","placement":{"alignX":"centre","alignY":"centre","centerX":0.5,"centerY":0.5},"style":{"color":"white","font":"serif","size":"large","stroke":"black","strokeWidth":"thin"},"text":"도쿄"}],"version":1}"#
        let decoded = try ClipCaptionsEnvelope.decode(Data(legacy.utf8))
        XCTAssertEqual(decoded.first?.style.size, .large)
        XCTAssertEqual(String(decoding: try XCTUnwrap(try ClipCaptionsEnvelope.encode(decoded)), as: UTF8.self), legacy)

        for (size, key) in [(ClipCaptionSize.small, "small"), (.medium, "medium"), (.large, "large")] {
            let json = String(decoding: try XCTUnwrap(try ClipCaptionsEnvelope.encode([sizedCaption(size: size)])), as: UTF8.self)
            XCTAssertTrue(json.contains("\"size\":\"\(key)\"") && json.contains("\"version\":1") && !json.contains("sizeLevel"), json)
        }
        let faded = String(decoding: try XCTUnwrap(try ClipCaptionsEnvelope.encode([sizedCaption(size: .large, opacity: 40)])), as: UTF8.self)
        XCTAssertTrue(faded.contains("\"version\":2") && faded.contains("\"size\":\"large\""))

        for level in [1, 279, 281, 579, 581, 777, 999, 1000] {
            let captions = [sizedCaption(size: ClipCaptionSize(level: level)), sizedCaption("261215 11:40", size: .small)]
            let data = try XCTUnwrap(try ClipCaptionsEnvelope.encode(captions))
            let json = String(decoding: data, as: UTF8.self)
            XCTAssertTrue(json.contains("\"version\":3") && json.contains("\"sizeLevel\":\(level)"), json)
            XCTAssertTrue(json.contains("\"size\":\"small\""), "the other caption keeps its preset key")
            XCTAssertEqual(try ClipCaptionsEnvelope.decode(data), captions, "lossless")
        }
    }

    func testMisversionedAmbiguousOrOutOfRangeSizesAreRejectedNeverGuessed() throws {
        let good = String(decoding: try XCTUnwrap(try ClipCaptionsEnvelope.encode([sizedCaption(size: ClipCaptionSize(level: 640))])), as: UTF8.self)
        for older in [1, 2] {
            let data = Data(good.replacingOccurrences(of: "\"version\":3", with: "\"version\":\(older)").utf8)
            XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(data), "version \(older) never carried a size level") {
                XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .invalidContent)
            }
        }
        let both = Data(good.replacingOccurrences(of: "\"sizeLevel\":640", with: "\"size\":\"large\",\"sizeLevel\":640").utf8)
        let neither = Data(good.replacingOccurrences(of: "\"sizeLevel\":640,", with: "").utf8)
        let outOfRange = Data(good.replacingOccurrences(of: "\"sizeLevel\":640", with: "\"sizeLevel\":1001").utf8)
        let negative = Data(good.replacingOccurrences(of: "\"sizeLevel\":640", with: "\"sizeLevel\":-1").utf8)
        let fractional = Data(good.replacingOccurrences(of: "\"sizeLevel\":640", with: "\"sizeLevel\":640.5").utf8)
        let unknownKey = Data(good.replacingOccurrences(of: "\"sizeLevel\":640", with: "\"size\":\"huge\"").utf8)
        for (data, name) in [(both, "both"), (neither, "neither"), (outOfRange, "1001"), (negative, "-1"), (fractional, "640.5"), (unknownKey, "huge")] {
            XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(data), name) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unreadable, name) }
        }
        let future = Data(good.replacingOccurrences(of: "\"version\":3", with: "\"version\":4").utf8)
        XCTAssertThrowsError(try ClipCaptionsEnvelope.decode(future)) { XCTAssertEqual($0 as? ClipCaptionsEnvelope.DecodingFailure, .unsupportedVersion(4)) }
    }

    func testCopyKeepsTheLevelUnderAFreshIdentity() {
        let source = sizedCaption(size: .maximum)
        let copy = source.copiedWithNewIdentity()
        XCTAssertNotEqual(copy.id, source.id)
        XCTAssertEqual(copy.style.size, .maximum)
    }

    func testAssistiveAdjustmentMovesFiftyLevelsAndStopsOnMarks() {
        XCTAssertEqual(CaptionSizeControl.stepped(0, up: true), 50)
        XCTAssertEqual(CaptionSizeControl.stepped(250, up: true), 280, "stops on 보통")
        XCTAssertEqual(CaptionSizeControl.stepped(280, up: true), 330)
        XCTAssertEqual(CaptionSizeControl.stepped(560, up: true), 580, "stops on 크게")
        XCTAssertEqual(CaptionSizeControl.stepped(980, up: true), 1000)
        XCTAssertEqual(CaptionSizeControl.stepped(1000, up: true), 1000)
        XCTAssertEqual(CaptionSizeControl.stepped(600, up: false), 580)
        XCTAssertEqual(CaptionSizeControl.stepped(300, up: false), 280)
        XCTAssertEqual(CaptionSizeControl.stepped(20, up: false), 0)
        XCTAssertEqual(CaptionSizeControl.markTitle(3), "최대")
    }
}

// MARK: - Layout and fitting

final class ClipCaptionSizeLayoutTests: XCTestCase {
    private let texts = ["TOKYO", "도쿄에서의 하루", "東京での一日", "261215 11:40", "첫 줄\n둘째 줄 🙂", "오늘은 도쿄 타워에 올라가서 야경을 보고 라멘을 먹었다 정말 즐거운 하루",
                         String(repeating: "도쿄 TOKYO 東京 ", count: 14)]

    /// Values recorded from the Revision 3 code (before the slider) for the three presets: font size, box half width /
    /// height and line count, 1080 × 1920 frame, centred, thick black outline. The presets must not move.
    private let revisionThree: [(String, String, Int, Double, Double, Double, Int)] = [
        ("gothic", "small", 0, 63.77760000000001, 139.19294408277028, 53.76796105130912, 1),
        ("gothic", "small", 1, 63.77760000000001, 259.3240328327703, 57.53638262162162, 1),
        ("gothic", "small", 2, 63.77760000000001, 219.5704781582703, 57.55519701362163, 1),
        ("gothic", "small", 4, 63.77760000000001, 178.04588127027029, 107.35145452787162, 2),
        ("gothic", "small", 5, 63.77760000000001, 507.55218205152033, 144.24277721537163, 3),
        ("gothic", "small", 6, 60.318140540540554, 505.111976371973, 301.7040817703784, 7),
        ("gothic", "medium", 0, 92.7, 188.5881101140203, 68.34595218802787, 1),
        ("gothic", "medium", 1, 92.7, 363.19725073902026, 73.82330912162163, 1),
        ("gothic", "medium", 2, 92.7, 305.41592127027025, 73.85065562162163, 1),
        ("gothic", "medium", 4, 92.7, 244.94700777027026, 146.22892201224664, 2),
        ("gothic", "medium", 5, 92.7, 475.9943210515202, 262.8860454497467, 4),
        ("gothic", "medium", 6, 59.835135135135204, 501.3096192584464, 299.46128481081115, 7),
        ("gothic", "large", 0, 145.3536, 278.5126431452703, 94.88537194974663, 1),
        ("gothic", "large", 1, 145.3536, 482.8167803327703, 201.17874062162164, 2),
        ("gothic", "large", 2, 145.3536, 461.69865103827027, 103.51674693362162, 1),
        ("gothic", "large", 4, 145.3536, 366.7413662702703, 217.00584999662163, 2),
        ("gothic", "large", 5, 109.0292756756756, 498.45092382939157, 305.3852179138512, 4),
        ("gothic", "large", 6, 60.59684324324327, 507.3060040004867, 302.9982154741623, 7),
        ("rounded", "small", 0, 63.77760000000001, 147.42653259027026, 52.218925221621625, 1),
        ("rounded", "small", 1, 63.77760000000001, 231.5268648302703, 58.75485366962163, 1),
        ("rounded", "small", 2, 63.77760000000001, 220.1071666622703, 58.50229437362163, 1),
        ("rounded", "small", 4, 63.77760000000001, 172.48606899027033, 131.90552865362164, 2),
        ("rounded", "small", 5, 63.77760000000001, 497.05852467027034, 119.94627198962164, 2),
        ("rounded", "small", 6, 60.318140540540554, 499.04476310918926, 302.59980615740545, 7),
        ("rounded", "medium", 0, 92.7, 200.5555352702703, 66.09444662162161, 1),
        ("rounded", "medium", 1, 92.7, 322.7943902702703, 75.59434262162162, 1),
        ("rounded", "medium", 2, 92.7, 306.19599177027027, 75.22725062162161, 1),
        ("rounded", "medium", 4, 92.7, 236.86588527027027, 181.91799812162162, 2),
        ("rounded", "medium", 5, 92.7, 492.49101027027035, 227.57135762162164, 3),
        ("rounded", "medium", 6, 61.56486486486493, 508.733930540541, 308.40738467567604, 7),
        ("rounded", "large", 0, 145.3536, 297.2775657902703, 91.35501122162162, 1),
        ("rounded", "large", 1, 145.3536, 488.9480904302703, 106.25084814962162, 1),
        ("rounded", "large", 2, 145.3536, 462.92180158227023, 105.67524789362162, 1),
        ("rounded", "large", 4, 145.3536, 354.07016619027036, 272.96633997362164, 2),
        ("rounded", "large", 5, 109.0292756756756, 495.7544083762159, 331.1453774836754, 4),
        ("rounded", "large", 6, 60.59684324324327, 501.210756903784, 303.89807859632447, 7),
        ("serif", "small", 0, 63.77760000000001, 161.3930297702703, 54.06100168412163, 1),
        ("serif", "small", 1, 63.77760000000001, 252.19763342652027, 58.42328987162163, 1),
        ("serif", "small", 2, 63.77760000000001, 225.58215473427026, 58.10623547762163, 1),
        ("serif", "small", 4, 63.77760000000001, 175.59878956714527, 107.85656813724663, 2),
        ("serif", "small", 5, 63.77760000000001, 495.1255153015201, 145.19134444974665, 3),
        ("serif", "small", 6, 55.128951351351375, 506.2978040031589, 278.0848110451893, 7),
        ("serif", "medium", 0, 92.7, 220.85567652027026, 68.77188334037163, 1),
        ("serif", "medium", 1, 92.7, 352.8391120671454, 75.11241849662161, 1),
        ("serif", "medium", 2, 92.7, 314.15382327027027, 74.65158362162163, 1),
        ("serif", "medium", 4, 92.7, 241.3901884343328, 146.96309877005913, 2),
        ("serif", "medium", 5, 92.7, 508.1378649968329, 201.33967289115287, 3),
        ("serif", "medium", 6, 54.645945945946025, 502.1271483625428, 275.8378409189193, 7),
        ("serif", "large", 0, 145.3536, 329.10818727027026, 95.5532319966216, 1),
        ("serif", "large", 1, 145.3536, 469.9819438952703, 202.3533510122466, 2),
        ("serif", "large", 2, 145.3536, 475.39968137427024, 104.77260203762162, 1),
        ("serif", "large", 4, 145.3536, 361.1642735515203, 218.15703915287162, 2),
        ("serif", "large", 5, 109.0292756756756, 483.90126511739834, 306.9546432297296, 4),
        ("serif", "large", 6, 55.40765405405409, 508.70434642706107, 279.38135274032453, 7),
        ("handwriting", "small", 0, 63.77760000000001, 130.5248308142703, 53.25020901362163, 1),
        ("handwriting", "small", 1, 63.77760000000001, 207.88961071827032, 61.59614574962162, 1),
        ("handwriting", "small", 2, 63.77760000000001, 231.54663588627028, 60.30975155762162, 1),
        ("handwriting", "small", 4, 63.77760000000001, 170.2379085902703, 113.63070296212163, 2),
        ("handwriting", "small", 5, 63.77760000000001, 482.08481974227027, 111.63668848562162, 2),
        ("handwriting", "small", 6, 62.04787027027028, 485.3740252990271, 312.41579090897307, 7),
        ("handwriting", "medium", 0, 92.7, 175.98910827027026, 67.59340562162163, 1),
        ("handwriting", "medium", 1, 92.7, 288.43791627027025, 79.72412762162162, 1),
        ("handwriting", "medium", 2, 92.7, 322.82312727027033, 77.85436862162163, 1),
        ("handwriting", "medium", 4, 92.7, 233.59821027027027, 155.3557479341216, 2),
        ("handwriting", "medium", 5, 92.7, 489.05369427027034, 215.49347462162163, 3),
        ("handwriting", "medium", 6, 61.56486486486493, 509.72758745946004, 310.1521329459463, 7),
        ("handwriting", "large", 0, 145.3536, 258.7574082542703, 93.70537893362163, 1),
        ("handwriting", "large", 1, 145.3536, 435.0771391982704, 112.72635102962164, 1),
        ("handwriting", "large", 2, 145.3536, 488.9931500462703, 109.7945689176216, 1),
        ("handwriting", "large", 4, 145.3536, 348.9464517902703, 231.31672724212163, 2),
        ("handwriting", "large", 5, 109.0292756756756, 487.9075714058375, 318.5672150953512, 4),
        ("handwriting", "large", 6, 62.326572972973, 487.4182315865949, 313.72196178248663, 7),
        ("boldGothic", "small", 0, 63.77760000000001, 146.51179737964526, 54.73054191849662, 1),
        ("boldGothic", "small", 1, 63.77760000000001, 260.4276842702703, 57.99478412162163, 1),
        ("boldGothic", "small", 2, 63.77760000000001, 218.94800878227028, 57.70060994162163, 1),
        ("boldGothic", "small", 4, 63.77760000000001, 178.0060202702703, 107.70148393412163, 2),
        ("boldGothic", "small", 5, 63.77760000000001, 508.80157527027023, 144.74726799662164, 3),
        ("boldGothic", "small", 6, 58.58841081081083, 502.95321068891224, 293.8058017254055, 7),
        ("boldGothic", "medium", 0, 92.7, 199.22597827808278, 69.74505228568412, 1),
        ("boldGothic", "medium", 1, 92.7, 364.8013952702703, 74.48959037162163, 1),
        ("boldGothic", "medium", 2, 92.7, 304.5111692702703, 74.06201162162162, 1),
        ("boldGothic", "medium", 4, 92.7, 244.88907027027028, 146.73768568412163, 2),
        ("boldGothic", "medium", 5, 92.7, 477.25808277027033, 263.6193169341217, 4),
        ("boldGothic", "medium", 6, 58.10540540540548, 499.05639198184184, 291.56190351351387, 7),
        ("boldGothic", "large", 0, 145.3536, 295.19282042652026, 97.07916090287162, 1),
        ("boldGothic", "large", 1, 145.3536, 484.63653927027036, 202.71176687162162, 2),
        ("boldGothic", "large", 2, 145.3536, 460.2799999022702, 103.84815314162162, 1),
        ("boldGothic", "large", 4, 145.3536, 366.65052027027025, 217.80359143412164, 2),
        ("boldGothic", "large", 5, 109.0292756756756, 500.441985797297, 306.2221027837836, 4),
        ("boldGothic", "large", 6, 58.867113513513544, 505.2017443356354, 295.1005708713515, 7),
    ]

    func testPresetsReproduceTheEarlierLayoutsExactly() {
        for (font, size, text, fontSize, halfWidth, halfHeight, lines) in revisionThree {
            let caption = sizedCaption(texts[text], font: ClipCaptionFont(rawValue: font)!,
                                       size: ClipCaptionSize(ClipCaptionSize.Preset(rawValue: size)!))
            let layout = ClipCaptionLayout(caption: caption, frameSize: outputFrame)
            let name = "\(font) \(size) #\(text)"
            XCTAssertEqual(Double(layout.fontSize), fontSize, accuracy: 1e-9, name)
            XCTAssertEqual(Double(layout.boxHalfWidth), halfWidth, accuracy: 1e-9, name)
            XCTAssertEqual(Double(layout.boxHalfHeight), halfHeight, accuracy: 1e-9, name)
            XCTAssertEqual(layout.lines.count, lines, name)
        }
    }

    func testSizeGrowsMonotonicallyAndContinuouslyAcrossTheWholeSlider() {
        for font in ClipCaptionFont.allCases {
            for text in ["TOKYO", "도쿄에서의 하루", "東京での一日", "261215 11:40", "첫 줄\n둘째 줄 🙂"] {
                var previous: ClipCaptionLayout?
                for level in stride(from: 0, through: 1000, by: 5) {
                    let layout = ClipCaptionLayout(caption: sizedCaption(text, font: font, size: ClipCaptionSize(level: level)), frameSize: outputFrame)
                    if let previous {
                        let name = "\(font) \(text) @\(level)"
                        XCTAssertGreaterThanOrEqual(layout.fontSize, previous.fontSize - 1e-9, name)
                        // With the same lines, what is painted grows on both axes. A caption that the B-1 rule wraps
                        // at a preset (도쿄에서의 하루 at 크게) becomes narrower and taller there — the preset is kept.
                        if layout.lines.count == previous.lines.count {
                            XCTAssertGreaterThanOrEqual(layout.contentHalfWidth, previous.contentHalfWidth - 1e-6, name)
                            XCTAssertGreaterThanOrEqual(layout.contentHalfHeight, previous.contentHalfHeight - 1e-6, name)
                        } else {
                            XCTAssertGreaterThan(layout.lines.count, previous.lines.count, "lines are only ever added: \(name)")
                        }
                        XCTAssertLessThan(layout.fontSize - previous.fontSize, 0.04 * previous.fontSize + 6, "no jump: \(name)")
                    }
                    previous = layout
                }
            }
        }
    }

    func testIntermediateLevelsLieBetweenTheirMarks() {
        let at = { (level: Int) in ClipCaptionLayout(caption: sizedCaption("도쿄", size: ClipCaptionSize(level: level)), frameSize: outputFrame).fontSize }
        XCTAssertEqual(at(140), (at(0) + at(280)) / 2, accuracy: 1e-6, "linear between 작게 and 보통")
        XCTAssertEqual(at(430), (at(280) + at(580)) / 2, accuracy: 1e-6, "linear between 보통 and 크게")
        XCTAssertEqual(at(790), (at(580) + at(1000)) / 2, accuracy: 1e-3, "linear between 크게 and 최대")
    }

    func testMaximumFillsTheWidthForATitleInEveryFace() {
        for font in ClipCaptionFont.allCases {
            for (stroke, width) in [(ClipCaptionStrokeColor?.none, ClipCaptionStrokeWidth.thin), (.black, .thin), (.black, .thick), (.white, .regular)] {
                let layout = ClipCaptionLayout(caption: sizedCaption("TOKYO", font: font, size: .maximum, stroke: stroke, width: width), frameSize: outputFrame)
                let name = "\(font) \(String(describing: stroke)) \(width)"
                XCTAssertEqual(2 * layout.contentHalfWidth, outputFrame.width, accuracy: 0.6, "ink + outline reaches both sides: \(name)")
                XCTAssertLessThanOrEqual(2 * layout.contentHalfWidth, outputFrame.width + 1e-6, name)
                XCTAssertLessThan(2 * layout.contentHalfHeight, outputFrame.height, name)
                XCTAssertEqual(layout.lines.count, 1, "one line: \(name)")
                XCTAssertEqual(ClipCaptionLayout.occupancy(of: layout.caption), .init(fillsHeight: false, percent: 100))
            }
        }
    }

    func testMaximumStopsAtTheHeightForATallCaptionAndKeepsLineBreaks() {
        let tall = sizedCaption("旅\n旅\n旅\n旅\n旅\n旅", font: .serif, size: .maximum)
        let layout = ClipCaptionLayout(caption: tall, frameSize: outputFrame)
        XCTAssertEqual(layout.lines.count, 6, "explicit line breaks kept")
        XCTAssertEqual(2 * layout.contentHalfHeight, outputFrame.height, accuracy: 0.6)
        XCTAssertLessThan(2 * layout.contentHalfWidth, outputFrame.width)
        XCTAssertEqual(ClipCaptionLayout.occupancy(of: tall), .init(fillsHeight: true, percent: 100))
        let large = ClipCaptionLayout(caption: sizedCaption("旅\n旅\n旅\n旅\n旅\n旅", font: .serif, size: .large), frameSize: outputFrame)
        XCTAssertEqual(ClipCaptionLayout.occupancy(of: large.caption).fillsHeight, true, "the axis is the one 최대 fills")
    }

    func testMaximumKeepsTheLargeLineBreaksForLongAndMultilineText() {
        for text in texts.dropFirst(4) {
            let large = ClipCaptionLayout(caption: sizedCaption(text, size: .large), frameSize: outputFrame)
            let maximum = ClipCaptionLayout(caption: sizedCaption(text, size: .maximum), frameSize: outputFrame)
            XCTAssertEqual(maximum.lines.map { CTLineGetStringRange($0.line).length }, large.lines.map { CTLineGetStringRange($0.line).length })
            XCTAssertEqual(maximum.lines.map(\.textOffset), large.lines.map(\.textOffset))
            XCTAssertGreaterThan(maximum.fontSize, large.fontSize, "최대 stays meaningful")
            let fill = max(2 * maximum.contentHalfWidth / outputFrame.width, 2 * maximum.contentHalfHeight / outputFrame.height)
            XCTAssertEqual(fill, 1, accuracy: 0.001, text)
        }
    }

    func testEveryScriptAndEmojiFitsAtMaximumOnSomeAxis() {
        for font in ClipCaptionFont.allCases {
            for text in ["도쿄", "東京", "あ", "17:05", "도쿄 TOKYO 東京", "🍜🙂", "도쿄!? “TOKYO”…", "가A"] {
                let layout = ClipCaptionLayout(caption: sizedCaption(text, font: font, size: .maximum), frameSize: outputFrame)
                let w = 2 * layout.contentHalfWidth / outputFrame.width, h = 2 * layout.contentHalfHeight / outputFrame.height
                XCTAssertLessThanOrEqual(max(w, h), 1 + 1e-6, "\(font) \(text)")
                XCTAssertGreaterThan(max(w, h), 0.999, "\(font) \(text)")
            }
        }
    }

    /// Rendered pixels: at 최대 the glyphs and the whole outline reach the frame edges but nothing is painted outside.
    func testMaximumPaintsUpToTheEdgesWithoutClipping() throws {
        let frame = CGSize(width: 540, height: 960), margin: CGFloat = 40
        for (text, font) in [("TOKYO", ClipCaptionFont.boldGothic), ("도쿄", .rounded), ("東京", .serif), ("旅\n旅\n旅\n旅\n旅\n旅", .gothic), ("🍜 TOKYO", .handwriting)] {
            let caption = sizedCaption(text, font: font, size: .maximum, stroke: .black, width: .thick, color: .yellow)
            let layout = ClipCaptionLayout(caption: caption, frameSize: frame)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: CGSize(width: frame.width + 2 * margin, height: frame.height + 2 * margin), format: format).image { context in
                context.cgContext.translateBy(x: margin, y: margin)
                layout.draw(in: context.cgContext)
            }
            let pixels = try XCTUnwrap(CaptionTestPixels(try XCTUnwrap(image.cgImage)))
            var minX = Int.max, maxX = Int.min, minY = Int.max, maxY = Int.min
            for y in 0..<pixels.height {
                for x in 0..<pixels.width where pixels.bytes[(y * pixels.width + x) * 4 + 3] > 24 {
                    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            let m = Int(margin), name = "\(font) \(text)"
            XCTAssertGreaterThanOrEqual(minX, m - 1, "nothing left of the frame: \(name)")
            XCTAssertLessThanOrEqual(maxX, m + Int(frame.width), "nothing right of the frame: \(name)")
            XCTAssertGreaterThanOrEqual(minY, m - 1, name)
            XCTAssertLessThanOrEqual(maxY, m + Int(frame.height), name)
            // Colour emoji are fitted by their typographic box (their drawn image has no outline to measure), which
            // is a little wider than the picture: a caption led by one may stop up to ~4 % short on that side.
            let slack = text.unicodeScalars.contains { $0.properties.isEmojiPresentation } ? Int(frame.width * 0.04) : 3
            let touchesSides = minX <= m + slack && maxX >= m + Int(frame.width) - 1 - slack
            let touchesEnds = minY <= m + 3 && maxY >= m + Int(frame.height) - 4
            XCTAssertTrue(touchesSides || touchesEnds, "reaches the limiting edges: \(name) \(minX)…\(maxX) × \(minY)…\(maxY)")
        }
    }

    func testOpacityAndColourNeverChangeGeometry() {
        for level in [0, 140, 280, 500, 580, 800, 1000] {
            let base = ClipCaptionLayout(caption: sizedCaption("도쿄 TOKYO", size: ClipCaptionSize(level: level)), frameSize: outputFrame)
            for (color, opacity) in [(ClipCaptionColor.yellow, 100), (.white, 30), (.sky, 10)] {
                let other = ClipCaptionLayout(caption: sizedCaption("도쿄 TOKYO", size: ClipCaptionSize(level: level), color: color, opacity: opacity), frameSize: outputFrame)
                XCTAssertEqual(other.fontSize, base.fontSize)
                XCTAssertEqual(other.boxRect, base.boxRect)
                XCTAssertEqual(other.contentRect, base.contentRect)
            }
        }
    }

    /// The cached `크게` lines carry the colour: two captions differing only in colour must each draw their own.
    func testCachedLinesNeverLeakAColourBetweenCaptions() throws {
        let frame = CGSize(width: 270, height: 480)
        func centrePixel(_ color: ClipCaptionColor) throws -> (Int, Int, Int) {
            let caption = sizedCaption("■", font: .gothic, size: ClipCaptionSize(level: 900), stroke: nil, color: color)
            let layout = ClipCaptionLayout(caption: caption, frameSize: frame)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: frame, format: format).image { layout.draw(in: $0.cgContext) }
            let pixels = try XCTUnwrap(CaptionTestPixels(try XCTUnwrap(image.cgImage)))
            return pixels.pixel(Int(layout.center.x), Int(layout.center.y))
        }
        let yellow = try centrePixel(.yellow), sky = try centrePixel(.sky)
        XCTAssertGreaterThan(yellow.0, 200)
        XCTAssertLessThan(sky.0, 190, "sky is drawn in sky, not the yellow cached first")
    }

    func testOccupancyIsTheShareOfTheLimitingDimension() {
        var previous = 0
        for level in stride(from: 0, through: 1000, by: 50) {
            let occupancy = ClipCaptionLayout.occupancy(of: sizedCaption("TOKYO", size: ClipCaptionSize(level: level)))
            XCTAssertFalse(occupancy.fillsHeight)
            XCTAssertGreaterThanOrEqual(occupancy.percent, previous)
            XCTAssertTrue(level == 1000 ? occupancy.percent == 100 : (1...99).contains(occupancy.percent), "\(level): \(occupancy.percent)")
            previous = occupancy.percent
        }
        let layout = ClipCaptionLayout(caption: sizedCaption("TOKYO", size: .medium), frameSize: outputFrame)
        XCTAssertEqual(ClipCaptionLayout.occupancy(of: layout.caption).percent, Int((200 * layout.contentHalfWidth / outputFrame.width).rounded()))
    }

    func testPositionIsConstrainedOnlyWhereTheCaptionFillsAndComesBack() {
        let corner = ClipCaptionPlacement(centerX: 0.25, centerY: 0.8, alignX: nil, alignY: nil)
        let small = ClipCaptionLayout(caption: sizedCaption("TOKYO", size: .small, placement: corner), frameSize: outputFrame)
        XCTAssertEqual(small.center.x, 0.25 * outputFrame.width, accuracy: 1e-6)
        XCTAssertEqual(small.center.y, 0.8 * outputFrame.height, accuracy: 1e-6)
        let widest = ClipCaptionLayout(caption: sizedCaption("TOKYO", size: .maximum, placement: corner), frameSize: outputFrame)
        XCTAssertEqual(widest.center.x, outputFrame.width / 2, accuracy: 1e-6, "a width-filling caption is centred horizontally")
        XCTAssertEqual(widest.center.y, 0.8 * outputFrame.height, accuracy: 1e-6, "and keeps its height")
        XCTAssertTrue(CGRect(origin: .zero, size: outputFrame).insetBy(dx: -0.01, dy: -0.01).contains(widest.contentRect))
        XCTAssertTrue(CGRect(origin: .zero, size: outputFrame).contains(widest.visibleBoxRect), "the selection box stays on screen")
        let tall = ClipCaptionLayout(caption: sizedCaption("旅\n旅\n旅\n旅\n旅\n旅", size: .maximum, placement: corner), frameSize: outputFrame)
        XCTAssertEqual(tall.center.y, outputFrame.height / 2, accuracy: 1e-6, "a height-filling caption is centred vertically")
        XCTAssertEqual(tall.center.x, 0.25 * outputFrame.width, accuracy: 1e-6, "and keeps its horizontal place")
        // The stored placement is untouched by size, so the caption returns once it is small again.
        let again = ClipCaptionLayout(caption: widest.caption.with(style: sizedCaption(size: .small).style), frameSize: outputFrame)
        XCTAssertEqual(again.center, small.center)
    }

    func testMaximumFollowsTextFontAndOutlineChanges() {
        let base = sizedCaption("TOKYO", size: .maximum)
        for variant in [base.with(text: "TOKYO TOWER"), base.with(text: "도쿄"),
                        base.with(style: ClipCaptionStyle(font: .handwriting, color: .white, stroke: .black, strokeWidth: .thick, size: .maximum)),
                        base.with(style: ClipCaptionStyle(font: .boldGothic, color: .white, stroke: nil, strokeWidth: .thin, size: .maximum)),
                        base.with(text: "TOKYO\nTOWER")] {
            let layout = ClipCaptionLayout(caption: variant, frameSize: outputFrame)
            let fill = max(2 * layout.contentHalfWidth / outputFrame.width, 2 * layout.contentHalfHeight / outputFrame.height)
            XCTAssertEqual(fill, 1, accuracy: 0.001, variant.text)
        }
    }

    func testSmallFramesScaleTheSameLayout() {
        for level in [0, 280, 444, 580, 820, 1000] {
            let caption = sizedCaption("도쿄 TOKYO", size: ClipCaptionSize(level: level))
            let full = ClipCaptionLayout(caption: caption, frameSize: outputFrame)
            let preview = ClipCaptionLayout(caption: caption, frameSize: CGSize(width: 270, height: 480))
            XCTAssertEqual(preview.fontSize * 4, full.fontSize, accuracy: 1e-6)
            XCTAssertEqual(preview.contentHalfWidth * 4, full.contentHalfWidth, accuracy: 1e-6)
        }
    }
}

// MARK: - Clip Edit draft

@MainActor
final class ClipCaptionSizeEditorTests: XCTestCase {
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

    private func addCaption(_ model: ProjectEditorModel, _ text: String, level: Int? = nil, opacity: Int? = nil,
                            file: StaticString = #filePath, line: UInt = #line) {
        model.beginNewCaption()
        XCTAssertEqual(model.editSession?.captionEditor?.style.size, .medium, "a new caption starts at 보통", file: file, line: line)
        model.updateCaptionText(text)
        if let level { model.updateCaptionSize(level) }
        if let opacity { model.updateCaptionOpacity(opacity) }
        XCTAssertTrue(model.applyCaptionEditor(), file: file, line: line)
    }

    func testLiveSliderClampsHidesTheSelectionAndKeepsAcrossTabsAndTools() throws {
        let (model, _) = try makeEditor(try makeProject())
        model.beginEditing()
        model.selectEditTool(.captions)
        model.beginNewCaption()
        model.updateCaptionText("TOKYO")
        model.selectCaptionCategory(.size)
        model.setCaptionSizeAdjusting(true)
        XCTAssertTrue(model.editSession?.captionEditor?.hidesSelection == true)
        for level in stride(from: 0, through: 1000, by: 125) {
            model.updateCaptionSize(level)
            XCTAssertEqual(model.editSession?.displayedCaptions.first?.style.size.level, level, "the preview follows the drag")
        }
        model.updateCaptionSize(-5)
        XCTAssertEqual(model.editSession?.captionEditor?.style.size, .small)
        model.updateCaptionSize(1200)
        XCTAssertEqual(model.editSession?.captionEditor?.style.size, .maximum)
        model.updateCaptionSize(720)
        model.setCaptionSizeAdjusting(false)
        XCTAssertFalse(model.editSession?.captionEditor?.hidesSelection ?? true)
        model.updateCaptionOpacity(30)
        XCTAssertEqual(model.editSession?.captionEditor?.style.size.level, 720, "opacity leaves the size alone")
        model.selectCaptionCategory(.font)
        model.selectCaptionCategory(.position)
        XCTAssertEqual(model.editSession?.captionEditor?.style.size.level, 720, "style tabs keep it")
        XCTAssertTrue(model.applyCaptionEditor())
        model.selectEditTool(.trim)
        model.selectEditTool(.framing)
        model.selectEditTool(.captions)
        XCTAssertEqual(model.editSession?.captions.first?.style.size.level, 720, "tool switches keep it")
        XCTAssertEqual(model.editSession?.captions.first?.style.opacity, 30)
    }

    func testSizeOnlyEditIsOneEntryWithUndoRedoAndReturningIsNoOp() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO")
        addCaption(model, "261215 11:40", level: 0)
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.size), [.medium, .small], "independent per caption")
        let saved = model.project.clips[0]
        XCTAssertEqual(repository.updateCount, 1)

        model.beginEditing()
        model.selectEditTool(.captions)
        let first = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.beginEditingCaption(id: first)
        model.updateCaptionSize(1000)
        XCTAssertTrue(model.applyCaptionEditor())
        XCTAssertTrue(model.editSession?.hasCaptionChanges == true)
        XCTAssertFalse(model.canDeleteEditingClip, "a changed size is a draft")
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, 2)
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.size), [.maximum, .small])
        XCTAssertEqual(model.project.clips[0].captions[0].placement, saved.captions[0].placement, "size never rewrites the position")
        XCTAssertEqual(model.undoTarget, .captions)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0], saved)
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.size), [.maximum, .small])

        let writes = repository.updateCount
        model.beginEditing()
        model.selectEditTool(.captions)
        model.beginEditingCaption(id: first)
        model.updateCaptionSize(333)
        model.updateCaptionSize(1000)
        XCTAssertTrue(model.applyCaptionEditor())
        XCTAssertFalse(model.editSession?.hasChanges ?? true)
        _ = await model.commitEditing()
        XCTAssertEqual(repository.updateCount, writes, "returning to the saved level writes nothing")
        XCTAssertEqual(model.undoTarget, .captions, "and adds no history entry")
    }

    func testNestedAndOuterCancelDiscardTheSize() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", level: 640)
        let id = try XCTUnwrap(model.editSession?.captions.first?.id)
        model.beginEditingCaption(id: id)
        model.updateCaptionSize(1000)
        model.cancelCaptionEditor()
        XCTAssertEqual(model.editSession?.captions.first?.style.size.level, 640, "nested 취소 restores the caption's size")
        model.cancelEditing()
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testCopyKeepsSizesWithFreshIdentitiesAndNoLink() async throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginEditing()
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", level: 1000, opacity: 30)
        addCaption(model, "261215 11:40", level: 444)
        _ = await model.commitEditing()
        model.select(project.clips[1].id)
        model.beginEditing()
        model.selectEditTool(.captions)
        XCTAssertEqual(model.copyPreviousCaptions(), 2)
        let copies = try XCTUnwrap(model.editSession?.captions)
        XCTAssertEqual(copies.map(\.style.size.level), [1000, 444])
        XCTAssertEqual(copies.map(\.style.opacity), [30, 100])
        XCTAssertTrue(Set(copies.map(\.id)).isDisjoint(with: model.project.clips[0].captions.map(\.id)))
        model.beginEditingCaption(id: copies[0].id)
        model.updateCaptionSize(0)
        XCTAssertTrue(model.applyCaptionEditor())
        _ = await model.commitEditing()
        XCTAssertEqual(model.project.clips[0].captions.map(\.style.size.level), [1000, 444], "the source is not linked")
        XCTAssertEqual(model.project.clips[1].captions.map(\.style.size.level), [0, 444])
    }

    func testSaveFailureKeepsTheSizeAndCombinedEditIsOneEntry() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        model.selectEditTool(.framing)
        let geometry = try XCTUnwrap(model.editSession?.framingGeometry)
        model.setCropRect(geometry.zoomed(geometry.defaultRect, by: 2, around: CGPoint(x: 540, y: 960)))
        model.selectEditTool(.captions)
        addCaption(model, "TOKYO", level: 1000, opacity: 30)
        repository.updateFails = true
        let failed = await model.commitEditing()
        XCTAssertFalse(failed)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(model.editSession?.captions.first?.style.size, .maximum, "the draft keeps the size")
        repository.updateFails = false
        model.editorMessage = nil
        let done = await model.commitEditing()
        XCTAssertTrue(done)
        let edited = model.project.clips[0]
        XCTAssertEqual(edited.captions.first?.style.size, .maximum)
        XCTAssertNotNil(edited.framing)
        XCTAssertEqual(model.undoTarget, .clipEdit)
        _ = await model.undo()
        XCTAssertEqual(model.project.clips[0], project.clips[0], "one Undo restores trim, framing and the caption")
        _ = await model.redo()
        XCTAssertEqual(model.project.clips[0], edited)
    }

    func testSizePersistsAcrossRelaunchAndOpeningDoesNotRewriteEarlierLists() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("caption-size-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let project = try makeProject()
        var committed: [ClipCaption] = []
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let swiftData = SwiftDataProjectRepository(modelContext: container.mainContext)
            let (model, _) = try makeEditor(project, repository: swiftData)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "TOKYO", level: 1000)
            addCaption(model, "도쿄 🙂", level: 580, opacity: 60)
            _ = await model.commitEditing()
            committed = model.project.clips[0].captions
            model.select(project.clips[1].id)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "OSAKA", level: 0)
            _ = await model.commitEditing()
            model.select(project.clips[2].id)
            model.beginEditing()
            model.selectEditTool(.captions)
            addCaption(model, "NARA", opacity: 45)
            _ = await model.commitEditing()
        }
        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let rows = try container.mainContext.fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }
        let stored = rows.map(\.captionsData)
        XCTAssertTrue(String(decoding: try XCTUnwrap(stored[0]), as: UTF8.self).contains("\"version\":3"))
        XCTAssertTrue(String(decoding: try XCTUnwrap(stored[1]), as: UTF8.self).contains("\"version\":1"), "a preset-only list stays version 1")
        XCTAssertTrue(String(decoding: try XCTUnwrap(stored[2]), as: UTF8.self).contains("\"version\":2"))
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        let loaded = try XCTUnwrap(try repository.project(id: project.id))
        XCTAssertEqual(loaded.clips[0].captions, committed)
        XCTAssertEqual(loaded.clips[0].captions.first?.style.size, .maximum, "최대 keeps its meaning")
        let model = ProjectEditorModel(project: loaded, repository: repository, thumbnails: FakeClipThumbnailProvider())
        model.beginEditing()
        model.selectEditTool(.captions)
        model.cancelEditing()
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }.map(\.captionsData),
                       stored, "opening and cancelling rewrites nothing")
    }
}
