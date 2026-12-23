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

/// ADR-051 (Japanese added 2026-12-22): English, Korean and Japanese are the app languages, English the development
/// and fallback language. Resource-level checks against the built app bundle.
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

    func testTheAppDeclaresEnglishKoreanAndJapaneseWithEnglishAsDevelopmentLanguage() {
        XCTAssertEqual(Set(Bundle.main.localizations.filter { $0 != "Base" }), ["en", "ja", "ko"])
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

    func testPermissionUsageDescriptionsExistInEveryLanguage() throws {
        for language in ["en", "ko", "ja"] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
            let strings = try XCTUnwrap(NSDictionary(contentsOf: URL(fileURLWithPath: path).appendingPathComponent("InfoPlist.strings")) as? [String: String])
            for key in ["NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryAddUsageDescription"] {
                XCTAssertFalse(try XCTUnwrap(strings[key]).isEmpty, "\(key) missing in \(language)")
            }
            // Owner-approved 2026-12-21: the add-only Photos access also saves the finished video (ADR-061).
            let photos = try XCTUnwrap(strings["NSPhotoLibraryAddUsageDescription"])
            let expected = ["ko": "촬영한 클립과 완성한 영상을 사진 보관함에 저장할 때 사용해요.",
                            "ja": "撮影したクリップと完成した動画を写真ライブラリに保存するときに使用します。",
                            "en": "Mellow saves your recorded clips and finished videos to your Photos library."]
            XCTAssertEqual(photos, expected[language])
        }
        XCTAssertEqual(Bundle.main.infoDictionary?["NSPhotoLibraryAddUsageDescription"] as? String,
                       "Mellow saves your recorded clips and finished videos to your Photos library.")
    }

    // MARK: Japanese (2026-12-22)

    /// Every catalog key has a Japanese value with the key's format values; no Hangul, and no Latin words other than
    /// the brand and the approved terms (`Mellow`, `Vlog`, `iPhone`, `BGM`, `OK`).
    func testEveryKeyIsTranslatedInJapaneseWithoutLeaks() throws {
        let english = try table("en"), japanese = try table("ja")
        XCTAssertEqual(Set(japanese.keys), Set(english.keys))
        XCTAssertEqual(japanese.count, english.count)
        let hangul = try NSRegularExpression(pattern: "[\u{AC00}-\u{D7A3}]")
        let latinWord = try NSRegularExpression(pattern: "[A-Za-z]{2,}")
        let japaneseScript = try NSRegularExpression(pattern: "[\u{3000}-\u{30FF}\u{4E00}-\u{9FFF}\u{FF01}-\u{FF5E}]")
        let formatOnly = try NSRegularExpression(pattern: "^[%@ /→–lld.%0-9]*$")
        for (key, value) in japanese {
            let range = NSRange(value.startIndex..., in: value)
            XCTAssertNil(hangul.firstMatch(in: value, range: range), "Korean in Japanese copy: \(key)")
            var stripped = value
            for allowed in ["Mellow", "Vlog", "iPhone", "BGM", "OK", "lld"] { stripped = stripped.replacingOccurrences(of: allowed, with: "") }
            XCTAssertNil(latinWord.firstMatch(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)), "English in Japanese copy: \(key)")
            XCTAssertEqual(specifiers(value), specifiers(key), "Japanese format mismatch: \(key)")
            if formatOnly.firstMatch(in: value, range: range) == nil && !["OK", "BGM"].contains(value) {
                XCTAssertNotNil(japaneseScript.firstMatch(in: value, range: range), "untranslated Japanese copy: \(key) = \(value)")
            }
        }
    }

    func testJapaneseDynamicValuesKeepTheirArgumentOrder() throws {
        let japanese = try table("ja")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["%lld개 중 %lld번째"]), 3, 2), "3件中2件目")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["%lld개 중 %lld번째 클립 편집"]), 3, 2), "クリップを編集中（3件中2件目）")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["Clip %lld of %lld, %@"]), 2, 3, "1.5秒"), "クリップ 2/3、1.5秒")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["%@부터 %@까지, %.1f초"]), "0:01", "0:04", 3.0), "0:01から0:04まで、3.0秒")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["준비 진행률 %lld%%"]), 50), "準備の進行状況 50%")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["%.1fs"]), 2.5), "2.5秒")
        XCTAssertEqual(String(format: try XCTUnwrap(japanese["영상을 만들려면 %@가 더 필요해요. 공간을 확보한 뒤 다시 시도해 주세요."]), "1.2 GB"),
                       "この動画を作成するには、あと1.2 GB必要です。空き容量を増やしてから、もう一度お試しください。")
    }

    /// Saving to Photos, sharing, discarding, deleting and replacing stay distinct in Japanese, and the deletion copy
    /// says the Photos originals stay.
    /// Owner review 2026-12-22: the editor's leave button has its own key, so it reads Back / 뒤로 / 戻る, while the
    /// clip-order control keeps the shared 뒤로 key that means "later in the order" (Later / 後ろへ).
    func testEditorLeaveButtonHasItsOwnBackLabel() throws {
        let english = try table("en"), korean = try table("ko"), japanese = try table("ja")
        XCTAssertEqual(ExportCopy.leave, "Back")
        XCTAssertEqual(english["Back"], "Back")
        XCTAssertEqual(korean["Back"], "뒤로")
        XCTAssertEqual(japanese["Back"], "戻る")
        XCTAssertEqual(english["뒤로"], "Later")
        XCTAssertEqual(japanese["뒤로"], "後ろへ")
    }

    func testJapaneseKeepsTheSaveShareDiscardDeleteDistinctions() throws {
        let japanese = try table("ja")
        func ja(_ key: String) throws -> String { try XCTUnwrap(japanese[key], key) }
        XCTAssertEqual(try ja(ExportCopy.saveToPhotos), "写真アプリに保存")
        XCTAssertEqual(try ja(ExportCopy.share), "共有")
        XCTAssertEqual(try ja(ExportCopy.discard), "破棄")
        XCTAssertEqual(try ja("삭제"), "削除")
        XCTAssertEqual(try ja(ExportCopy.recoveredTitle), "未保存の動画があります")
        XCTAssertEqual(try ja(ExportCopy.recoveredMessage), "保存または共有できます。")
        XCTAssertEqual(try ja(ExportCopy.projectChangeTitle), "未保存の完成動画があります")
        XCTAssertEqual(try ja(ExportCopy.deleteMessage), "プロジェクトを削除すると、前に作成した動画も削除されます。\n残すには、先に保存または共有してください。")
        XCTAssertEqual(try ja(ExportCopy.replaceMessage), "新しいプロジェクトを作成すると、前に作成した動画は削除されます。\n残すには、先に保存または共有してください。")
        XCTAssertEqual(try ja(ExportCopy.discardAndDelete), "破棄して削除")
        let projectDeletion = try ja("이 프로젝트와 Mellow에 저장된 프로젝트 영상이 삭제돼요. 사진 앱의 원본 영상은 그대로예요.")
        XCTAssertTrue(projectDeletion.hasSuffix("写真アプリの元の動画はそのまま残ります。"), projectDeletion)
        XCTAssertEqual(Set([ExportCopy.saveToPhotos, ExportCopy.share, ExportCopy.discard, "삭제", "클립 교체"].map { japanese[$0] }).count, 5)
        XCTAssertNotEqual(try ja(ExportCopy.resultTitle(.uncertain)), try ja(ExportCopy.recoveredTitle))
    }
}

/// ADR-063 (Option C): width classes from the window's logical width and the approved typography matrix.
final class MellowTypographyTests: XCTestCase {
    func testWidthClassBoundaries() {
        let expected: [(CGFloat, MellowWidthClass)] = [
            (320, .compact), (375, .compact), (389.5, .compact), (390, .compact), (393, .compact), (399.99, .compact),
            (400, .standard), (402, .standard), (419.99, .standard),
            (420, .wide), (428, .wide), (430, .wide), (440, .wide), (1024, .wide),
        ]
        for (width, widthClass) in expected {
            XCTAssertEqual(MellowWidthClass(width: width), widthClass, "\(width)pt")
        }
        XCTAssertEqual(MellowWidthClass(width: 0), .compact, "an unmeasured window falls back to Compact")
    }

    func testApprovedTypographyMatrix() {
        let matrix: [(MellowTextRole, CGFloat, CGFloat, CGFloat)] = [
            (.screenHeading, 22, 23, 24), (.sectionHeading, 20, 21, 22), (.stageHeading, 17, 17, 18),
            (.primaryAction, 17, 17, 18), (.body, 17, 17, 17), (.supporting, 15, 15, 15), (.footnote, 13, 13, 13),
            (.toolLabel, 12, 12, 13), (.metadata, 11, 11, 11),
        ]
        XCTAssertEqual(matrix.count, MellowTextRole.allCases.count)
        for (role, compact, standard, wide) in matrix {
            XCTAssertEqual(role.baseSize(for: .compact), compact, "\(role)")
            XCTAssertEqual(role.baseSize(for: .standard), standard, "\(role)")
            XCTAssertEqual(role.baseSize(for: .wide), wide, "\(role)")
        }
    }

    /// Compact keeps the approved semantic style exactly, and the Compact base sizes are that style's default sizes.
    func testCompactIsTheUnchangedSemanticStyle() {
        for role in MellowTextRole.allCases {
            XCTAssertEqual(MellowTypography.font(role, widthClass: .compact, dynamicTypeSize: .large), role.semanticFont, "\(role)")
            XCTAssertEqual(MellowTypography.font(role, weight: .semibold, widthClass: .compact, dynamicTypeSize: .xxxLarge),
                           role.semanticFont.weight(.semibold), "\(role)")
            XCTAssertEqual(MellowTypography.pointSize(role, widthClass: .compact, dynamicTypeSize: .large), role.baseSize(for: .compact),
                           accuracy: 0.01, "\(role) default size")
        }
        // A role whose Standard size equals Compact also stays semantic there.
        XCTAssertEqual(MellowTypography.font(.stageHeading, widthClass: .standard, dynamicTypeSize: .large), Font.headline)
    }

    /// Larger sizes scale once, along the role's own Dynamic Type curve, by the same ratio as the Compact size.
    func testStandardAndWideScaleWithDynamicTypeOnce() {
        for role in MellowTextRole.allCases {
            for size in [DynamicTypeSize.xSmall, .large, .xxxLarge, .accessibility1, .accessibility3, .accessibility5] {
                let compact = MellowTypography.pointSize(role, widthClass: .compact, dynamicTypeSize: size)
                for widthClass in [MellowWidthClass.standard, .wide] {
                    let scaled = MellowTypography.pointSize(role, widthClass: widthClass, dynamicTypeSize: size)
                    let ratio = role.baseSize(for: widthClass) / role.baseSize(for: .compact)
                    XCTAssertEqual(scaled, compact * ratio, accuracy: 0.6, "\(role) \(widthClass) \(size)")
                }
            }
        }
        XCTAssertEqual(MellowTypography.pointSize(.screenHeading, widthClass: .wide, dynamicTypeSize: .large), 24, accuracy: 0.01)
        XCTAssertGreaterThan(MellowTypography.pointSize(.screenHeading, widthClass: .wide, dynamicTypeSize: .accessibility3), 40)
    }

    /// ADR-063 D1-B: accessibility text sizes drop only the width step; ordinary sizes keep the measured width class.
    func testAccessibilityTextSizesUseCompactTypographyAtEveryWidth() {
        for size in DynamicTypeSize.allCases {
            for measured in MellowWidthClass.allCases {
                let typography = MellowTypography.typographyWidthClass(measured: measured, systemDynamicTypeSize: size)
                XCTAssertEqual(typography, size.isAccessibilitySize ? .compact : measured, "\(size) \(measured)")
            }
        }
    }

    /// At an accessibility size the font is exactly the unchanged semantic style for every role, so native Dynamic Type
    /// scaling is the only scaling and nothing is capped or reduced.
    func testAccessibilityTextSizesKeepTheSemanticStyle() {
        for role in MellowTextRole.allCases {
            for measured in MellowWidthClass.allCases {
                let typography = MellowTypography.typographyWidthClass(measured: measured, systemDynamicTypeSize: .accessibility3)
                XCTAssertEqual(MellowTypography.font(role, widthClass: typography, dynamicTypeSize: .accessibility3), role.semanticFont, "\(role) \(measured)")
            }
        }
    }
}

/// ADR-063 A1–A7: the accessibility-size layouts switch on exactly at AX1–AX5 and keep the approved ordinary layouts.
final class MellowAccessibilityLayoutTests: XCTestCase {
    func testAccessibilityLayoutSwitchesOnExactlyAtAccessibilitySizes() {
        for size in DynamicTypeSize.allCases {
            XCTAssertEqual(MellowTypography.usesAccessibilityLayout(systemDynamicTypeSize: size), size >= .accessibility1, "\(size)")
        }
    }

    func testAccessibilityLayoutIsOffByDefault() {
        XCTAssertFalse(EnvironmentValues().mellowAccessibilityTextSize)
    }

    func testExportResultPanelKeepsTheHalfSheetAtOrdinarySizes() {
        XCTAssertEqual(ExportFlowPresentation.resultDetents(accessibilityTextSize: false), [.medium])
        XCTAssertEqual(ExportFlowPresentation.resultDetents(accessibilityTextSize: true), [.large])
    }

    func testCaptionFontsSitThreeAndTwoAtAccessibilitySizes() {
        let columns = CaptionStyleOptions.accessibilityFontColumns
        XCTAssertEqual(columns, 3)
        let fonts = ClipCaptionFont.allCases.count
        XCTAssertEqual(fonts, 5)
        XCTAssertEqual((fonts + columns - 1) / columns, 2, "two rows: 3 + 2")
        XCTAssertEqual(fonts - columns, 2)
    }
}

/// App Store 1.0 release compliance: the privacy manifest and export-compliance key ship inside the app bundle.
final class ReleaseComplianceTests: XCTestCase {
    func testPrivacyManifestDeclaresNoTrackingNoCollectionAndTheRequiredReasons() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"), "PrivacyInfo.xcprivacy is in the app bundle")
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((plist["NSPrivacyTrackingDomains"] as? [String])?.count, 0)
        XCTAssertEqual((plist["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
        let types = try XCTUnwrap(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        var reasons: [String: [String]] = [:]
        for entry in types {
            reasons[try XCTUnwrap(entry["NSPrivacyAccessedAPIType"] as? String)] = try XCTUnwrap(entry["NSPrivacyAccessedAPITypeReasons"] as? [String])
        }
        XCTAssertEqual(reasons, [
            "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"],
            "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"],
            "NSPrivacyAccessedAPICategoryDiskSpace": ["E174.1", "85F4.1"],
        ])
    }

    func testExportComplianceKeyIsBooleanFalse() {
        let value = Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption")
        XCTAssertEqual(value as? Bool, false)
        XCTAssertTrue(value is NSNumber, "a Boolean, not a string")
    }
}
