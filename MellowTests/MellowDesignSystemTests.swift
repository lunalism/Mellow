import SwiftUI
import XCTest
@testable import Mellow

/// Canonical Mellow Signature Colors (DESIGN.md): exact foundation values and gradient order.
final class MellowDesignSystemTests: XCTestCase {
    private func hex(_ color: Color) -> UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a))
        return (UInt32((r * 255).rounded()) << 16) | (UInt32((g * 255).rounded()) << 8) | UInt32((b * 255).rounded())
    }

    func testFoundationPaletteMatchesCanonicalValues() {
        XCTAssertEqual(hex(MellowDesignSystem.signaturePeach50), 0xFFD7C7)
        XCTAssertEqual(hex(MellowDesignSystem.signaturePeach100), 0xFFB89C)
        XCTAssertEqual(hex(MellowDesignSystem.signaturePeach300), 0xFF8A65)
        XCTAssertEqual(hex(MellowDesignSystem.signatureOrange400), 0xFF7A45)
        XCTAssertEqual(hex(MellowDesignSystem.signatureOrange500), 0xFF5E3A)
    }

    func testSignatureGradientIsPeach300ToOrange400ToOrange500() {
        XCTAssertEqual(MellowDesignSystem.signatureGradientColors.map(hex), [0xFF8A65, 0xFF7A45, 0xFF5E3A])
    }

    func testSignatureForegroundIsNearBlackNotWhite() {
        XCTAssertEqual(hex(MellowDesignSystem.signatureForeground), 0x1C1C1E)
    }
}

/// ADR-051: English and Korean are the two V1 app languages. Resource-level checks against the built app bundle.
final class MellowLocalizationTests: XCTestCase {
    private func table(_ language: String) throws -> [String: String] {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), "\(language).lproj is missing from the app")
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
    }

    private func specifiers(_ text: String) -> [String] {
        let pattern = try! NSRegularExpression(pattern: "%(?:\\d+\\$)?(lld|@|\\.1f|%)")
        return pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .map { String(text[Range($0.range(at: 1), in: text)!]) }.sorted()
    }

    func testTheAppDeclaresExactlyEnglishAndKoreanWithEnglishAsDevelopmentLanguage() {
        XCTAssertEqual(Set(Bundle.main.localizations.filter { $0 != "Base" }), ["en", "ko"])
        XCTAssertEqual(Bundle.main.developmentLocalization, "en")
    }

    func testEveryKeyIsTranslatedInBothLanguagesWithoutLeaks() throws {
        let english = try table("en"), korean = try table("ko")
        XCTAssertEqual(Set(english.keys), Set(korean.keys))
        XCTAssertGreaterThan(english.count, 190)
        let hangul = try NSRegularExpression(pattern: "[\u{AC00}-\u{D7A3}]")
        let latinWord = try NSRegularExpression(pattern: "[A-Za-z]{2,}")
        for (key, value) in english {
            XCTAssertNil(hangul.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)), "Korean in English copy: \(key)")
            XCTAssertEqual(specifiers(value), specifiers(key), "English format mismatch: \(key)")
        }
        for (key, value) in korean {
            var stripped = value
            for allowed in ["Mellow", "Vlog", "iPhone", "lld"] { stripped = stripped.replacingOccurrences(of: allowed, with: "") }
            XCTAssertNil(latinWord.firstMatch(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)), "English in Korean copy: \(key)")
            XCTAssertEqual(specifiers(value), specifiers(key), "Korean format mismatch: \(key)")
        }
    }

    func testApprovedCopyIsPreservedInItsOriginalLanguage() throws {
        let english = try table("en"), korean = try table("ko")
        for (key, value) in english where key.unicodeScalars.allSatisfy({ !(0xAC00...0xD7A3).contains($0.value) }) {
            XCTAssertEqual(value, key, "approved English copy must not change")
        }
        for (key, value) in korean where key.unicodeScalars.contains(where: { (0xAC00...0xD7A3).contains($0.value) }) {
            XCTAssertEqual(value, key, "approved Korean copy must not change")
        }
    }

    func testPhotosSaveFailureAndPermissionDeniedCopyInBothLanguages() {
        let retained = "Mellow kept this clip and will try to save it to Photos the next time the app starts."
        XCTAssertEqual(MellowLocalization.string(retained, language: "en"), retained)
        XCTAssertEqual(MellowLocalization.string(retained, language: "ko"), "촬영한 영상은 Mellow에 보관했어요. 다음에 앱을 실행하면 사진 앱에 다시 저장해 볼게요.")
        let denied = "Allow Mellow to add to your Photos library in Settings."
        XCTAssertEqual(MellowLocalization.string(denied, language: "ko"), "설정에서 Mellow가 사진 보관함에 추가할 수 있도록 허용해주세요.")
        XCTAssertNotEqual(MellowLocalization.string(denied, language: "ko"), MellowLocalization.string(retained, language: "ko"))
        XCTAssertEqual(MellowLocalization.string("Couldn’t save clip", language: "ko"), "클립을 저장하지 못했어요")
        XCTAssertEqual(MellowLocalization.string("Open Settings", language: "ko"), "설정 열기")
        XCTAssertEqual(MellowLocalization.string("OK", language: "ko"), "확인")
    }

    func testDynamicValuesAreFormattedPerLanguage() throws {
        let english = try table("en"), korean = try table("ko")
        XCTAssertEqual(String(format: try XCTUnwrap(english["%lld개 중 %lld번째"]), 3, 2), "2 of 3")
        XCTAssertEqual(String(format: try XCTUnwrap(korean["%lld개 중 %lld번째"]), 3, 2), "3개 중 2번째")
        XCTAssertEqual(String(format: try XCTUnwrap(korean["Clip %lld of %lld, %@"]), 2, 3, "1.5초"), "클립 3개 중 2번째, 1.5초")
        XCTAssertEqual(String(format: try XCTUnwrap(english["준비 진행률 %lld%%"]), 50), "Preparation progress 50%")
        XCTAssertEqual(String(format: try XCTUnwrap(korean["%.1fs"]), 2.5), "2.5초")
    }

    /// Owner-approved final copy 2026-12-21 (ADR-061): the recovery body (ko-16) and the deletion warning (ko-15).
    func testFinalRecoveryAndDeletionWarningCopyInBothLanguages() throws {
        let english = try table("en"), korean = try table("ko")
        XCTAssertEqual(ExportCopy.recoveredTitle, "저장하지 않은 영상이 있어요")
        XCTAssertEqual(korean[ExportCopy.recoveredMessage], "저장하거나 공유할 수 있어요.")
        XCTAssertEqual(english[ExportCopy.recoveredMessage], "You can save or share it.")
        XCTAssertEqual(ExportCopy.projectChangeTitle, "저장하지 않은 완성 영상이 있어요")
        XCTAssertEqual(korean[ExportCopy.deleteMessage], "프로젝트를 삭제하면 이전에 만든 영상도 삭제돼요.\n남기려면 먼저 저장하거나 공유해 주세요.")
        XCTAssertEqual(english[ExportCopy.deleteMessage], "Deleting the project also deletes the video you made earlier.\nTo keep it, save or share it first.")
        XCTAssertEqual([ExportCopy.keepVideo, ExportCopy.discardAndDelete], ["취소", "버리고 삭제"])
        // The uncertain save keeps its own warning.
        XCTAssertNotEqual(ExportCopy.resultTitle(.uncertain), ExportCopy.recoveredTitle)
    }

    func testPermissionUsageDescriptionsExistInBothLanguages() throws {
        for language in ["en", "ko"] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
            let strings = try XCTUnwrap(NSDictionary(contentsOf: URL(fileURLWithPath: path).appendingPathComponent("InfoPlist.strings")) as? [String: String])
            for key in ["NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryAddUsageDescription"] {
                XCTAssertFalse(try XCTUnwrap(strings[key]).isEmpty, "\(key) missing in \(language)")
            }
            // Owner-approved 2026-12-21: the add-only Photos access also saves the finished video (ADR-061).
            let photos = try XCTUnwrap(strings["NSPhotoLibraryAddUsageDescription"])
            XCTAssertEqual(photos, language == "ko" ? "촬영한 클립과 완성한 영상을 사진 보관함에 저장할 때 사용해요."
                                                    : "Mellow saves your recorded clips and finished videos to your Photos library.")
        }
        XCTAssertEqual(Bundle.main.infoDictionary?["NSPhotoLibraryAddUsageDescription"] as? String,
                       "Mellow saves your recorded clips and finished videos to your Photos library.")
    }
}
