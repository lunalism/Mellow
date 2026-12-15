import SwiftUI

enum MellowDesignSystem {
    static let brandBackground = Color(uiColor: .systemBackground)
    // Small metadata uses label contrast; font size carries its secondary hierarchy.
    static let secondaryText = Color(uiColor: .label)

    // MARK: - Mellow Signature Colors (DESIGN.md "Mellow Signature Colors")

    /// Foundation palette — the warm family promoted from the Recording Progress Ring. Canonical
    /// values; identical in Light and Dark (the foreground adapts to them, never the reverse).
    static let signaturePeach50 = Color(hex: 0xFFD7C7)
    static let signaturePeach100 = Color(hex: 0xFFB89C)
    static let signaturePeach300 = Color(hex: 0xFF8A65)
    static let signatureOrange400 = Color(hex: 0xFF7A45)
    static let signatureOrange500 = Color(hex: 0xFF5E3A)

    /// Signature Gradient stops: Peach 300 → Orange 400 → Orange 500. Positive creation / capture /
    /// primary-action energy; never for destructive, error, warning or disabled controls.
    static let signatureGradientColors: [Color] = [signaturePeach300, signatureOrange400, signatureOrange500]

    /// Horizontal Signature Gradient for rectangular primary actions.
    static let signatureGradient = LinearGradient(
        colors: signatureGradientColors, startPoint: .leading, endPoint: .trailing
    )

    /// Foreground for text / symbols on the Signature Gradient. Near-black in both appearances: the
    /// palette does not carry white text at normal sizes, so readability wins over "light on brand".
    static let signatureForeground = Color(hex: 0x1C1C1E)
}

extension Color {
    /// Opaque sRGB colour from a 24-bit `0xRRGGBB` literal.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

// MARK: - Localization (ADR-051: English and Korean are the two V1 app languages)

/// App-owned copy is looked up in `Localizable.xcstrings` by its ORIGINAL approved text: the approved Korean copy of
/// Projects / Editor / import and the approved English copy of Camera / Onboarding are the keys, and the catalog
/// supplies the other language. The lookup follows the standard iOS app-language preference (per-app language
/// included) through `Bundle.main`.
enum MellowLocalization {
    #if DEBUG
    /// Original-copy mode (tests only, never Release): every key is returned as written, so existing tests keep
    /// asserting the approved copy — Korean for Projects / Editor, English for Camera — whatever the simulator
    /// language is. On inside the unit-test host and for every `-uiTestCamera` UI-test launch; a language test opts
    /// back into the real catalog lookup with `-uiTestLocalizedCopy`.
    static let usesOriginalCopy: Bool = {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiTestLocalizedCopy") { return false }
        return ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil || arguments.contains("-uiTestCamera")
    }()
    #endif

    static func string(_ key: String) -> String {
        #if DEBUG
        if usesOriginalCopy { return key }
        #endif
        return Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }

    /// The catalog's value for `key` in one specific language (`en` / `ko`), or nil when that table has no entry.
    /// For resource-level checks; never used to present UI.
    static func string(_ key: String, language: String) -> String? {
        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: path) else { return nil }
        let missing = "\u{1}missing"
        let value = bundle.localizedString(forKey: key, value: missing, table: nil)
        return value == missing ? nil : value
    }
}

/// Localized app copy. `key` is the original approved text.
func L(_ key: String) -> String { MellowLocalization.string(key) }

/// Localized app copy with values: `key` is the original approved format (`%lld`, `%@`, `%.1f`); numbers are formatted
/// for the current locale and the translation may reorder the values.
func L(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: MellowLocalization.string(key), locale: .current, arguments: arguments)
}
