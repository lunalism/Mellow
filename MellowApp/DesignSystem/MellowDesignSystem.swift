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

// MARK: - Width-adaptive typography (ADR-063, Option C)

/// Layout width class from the app window's available width in logical points (never the device model, pixel size or
/// `UIScreen.main`). Compact (< 400pt) is the approved baseline and the safe fallback for anything narrower than the
/// 390pt optimisation floor; Standard is 400–419pt; Wide is 420pt and up.
enum MellowWidthClass: String, CaseIterable, Sendable {
    case compact, standard, wide

    static let standardMinimumWidth: CGFloat = 400
    static let wideMinimumWidth: CGFloat = 420

    init(width: CGFloat) {
        if width >= Self.wideMinimumWidth {
            self = .wide
        } else if width >= Self.standardMinimumWidth {
            self = .standard
        } else {
            self = .compact
        }
    }
}

/// App-UI text roles that follow the approved width-class matrix. Video caption rendering never uses these.
/// Base sizes are points at the default Dynamic Type size; the Compact column equals the semantic text style the role
/// already used, so Compact renders exactly the approved semantic font.
enum MellowTextRole: CaseIterable, Sendable {
    case screenHeading, sectionHeading, stageHeading, primaryAction, body, supporting, footnote, toolLabel, metadata

    /// The semantic style the role used before Option C; also the Dynamic Type curve its sizes scale along.
    var textStyle: Font.TextStyle {
        switch self {
        case .screenHeading: .title2
        case .sectionHeading: .title3
        case .stageHeading: .headline
        case .primaryAction: .headline
        case .body: .body
        case .supporting: .subheadline
        case .footnote: .footnote
        case .toolLabel: .caption
        case .metadata: .caption2
        }
    }

    func baseSize(for widthClass: MellowWidthClass) -> CGFloat {
        let sizes: (compact: CGFloat, standard: CGFloat, wide: CGFloat) = switch self {
        case .screenHeading: (22, 23, 24)
        case .sectionHeading: (20, 21, 22)
        case .stageHeading: (17, 17, 18)
        case .primaryAction: (17, 17, 18)
        case .body: (17, 17, 17)
        case .supporting: (15, 15, 15)
        case .footnote: (13, 13, 13)
        case .toolLabel: (12, 12, 13)
        case .metadata: (11, 11, 11)
        }
        return switch widthClass {
        case .compact: sizes.compact
        case .standard: sizes.standard
        case .wide: sizes.wide
        }
    }

    /// The exact semantic font the role used before Option C (`.title2`, `.headline`, …).
    var semanticFont: Font {
        switch self {
        case .screenHeading: .title2
        case .sectionHeading: .title3
        case .stageHeading, .primaryAction: .headline
        case .body: .body
        case .supporting: .subheadline
        case .footnote: .footnote
        case .toolLabel: .caption
        case .metadata: .caption2
        }
    }

    /// Weight of the semantic style itself (`headline` is semibold); explicit weights at call sites override it.
    var defaultWeight: Font.Weight { textStyle == .headline ? .semibold : .regular }

    fileprivate var uiTextStyle: UIFont.TextStyle {
        switch textStyle {
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

enum MellowTypography {
    /// The width class typography uses (ADR-063 D1-B): when the system text size is an accessibility size, text is already
    /// large, so the extra width-based increase is dropped and every width uses the Compact (unchanged semantic) sizes.
    /// Native Dynamic Type scaling is untouched; only the additional width step is removed.
    /// ADR-063 A1–A7: components switch to their accessibility-size layout exactly when the user's system text size is an
    /// accessibility size (AX1–AX5) — the same boundary as D1-B.
    static func usesAccessibilityLayout(systemDynamicTypeSize: DynamicTypeSize) -> Bool {
        systemDynamicTypeSize.isAccessibilitySize
    }

    static func typographyWidthClass(measured widthClass: MellowWidthClass, systemDynamicTypeSize: DynamicTypeSize) -> MellowWidthClass {
        systemDynamicTypeSize.isAccessibilitySize ? .compact : widthClass
    }

    /// Point size for `role` at `dynamicTypeSize`: the width-class base size scaled once along the role's own Dynamic
    /// Type curve (`UIFontMetrics`), so a larger text setting grows Standard / Wide exactly as it grows Compact.
    static func pointSize(_ role: MellowTextRole, widthClass: MellowWidthClass, dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return UIFontMetrics(forTextStyle: role.uiTextStyle).scaledValue(for: role.baseSize(for: widthClass), compatibleWith: traits)
    }

    /// The font for `role`. When the width class keeps the Compact base size, this is the unchanged semantic style;
    /// otherwise a system font at `pointSize`, which already includes Dynamic Type (never scaled a second time).
    static func font(_ role: MellowTextRole, weight: Font.Weight? = nil, widthClass: MellowWidthClass,
                     dynamicTypeSize: DynamicTypeSize) -> Font {
        if role.baseSize(for: widthClass) == role.baseSize(for: .compact) {
            let semantic = role.semanticFont
            return weight.map { semantic.weight($0) } ?? semantic
        }
        return .system(size: pointSize(role, widthClass: widthClass, dynamicTypeSize: dynamicTypeSize),
                       weight: weight ?? role.defaultWeight)
    }
}

private struct MellowWidthClassKey: EnvironmentKey {
    static let defaultValue: MellowWidthClass = .compact
}

extension EnvironmentValues {
    /// The typography width class, set once at the scene root from the window's available width and the system text
    /// size (Compact at accessibility sizes, ADR-063 D1-B); sheets and covers inherit it.
    var mellowWidthClass: MellowWidthClass {
        get { self[MellowWidthClassKey.self] }
        set { self[MellowWidthClassKey.self] = newValue }
    }
}

private struct MellowAccessibilityTextSizeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether the user's own system text size is an accessibility size (AX1–AX5), read once at the scene root above every
    /// `.dynamicTypeSize(...)` clamp. Components use it to switch to their accessibility-size layout (ADR-063 A-series) even
    /// where a local clamp keeps their own `dynamicTypeSize` below the accessibility range.
    var mellowAccessibilityTextSize: Bool {
        get { self[MellowAccessibilityTextSizeKey.self] }
        set { self[MellowAccessibilityTextSizeKey.self] = newValue }
    }
}

private struct MellowRoleFont: ViewModifier {
    let role: MellowTextRole
    let weight: Font.Weight?
    let monospacedDigits: Bool
    @Environment(\.mellowWidthClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let font = MellowTypography.font(role, weight: weight, widthClass: widthClass, dynamicTypeSize: dynamicTypeSize)
        content.font(monospacedDigits ? font.monospacedDigit() : font)
    }
}

/// Measures the scene root's available width and publishes the typography width class to the whole hierarchy. The
/// root sits above every `.dynamicTypeSize(...)` clamp, so `systemDynamicTypeSize` is the user's own setting.
private struct MellowWidthClassReader: ViewModifier {
    @State private var width: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var systemDynamicTypeSize

    func body(content: Content) -> some View {
        let typographyClass = MellowTypography.typographyWidthClass(measured: MellowWidthClass(width: width),
                                                                    systemDynamicTypeSize: systemDynamicTypeSize)
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .environment(\.mellowWidthClass, typographyClass)
            .environment(\.mellowAccessibilityTextSize, MellowTypography.usesAccessibilityLayout(systemDynamicTypeSize: systemDynamicTypeSize))
            #if DEBUG
            .overlay(alignment: .topLeading) { MellowWidthClassProbe(width: width, typographyClass: typographyClass) }
            #endif
    }
}

#if DEBUG
/// UI-test seam (`-uiTestReportWidthClass` only): a tiny element whose label reports the measured class, the measured
/// width and the typography class in use.
private struct MellowWidthClassProbe: View {
    let width: CGFloat
    let typographyClass: MellowWidthClass
    private static let isEnabled = ProcessInfo.processInfo.arguments.contains("-uiTestReportWidthClass")

    var body: some View {
        if Self.isEnabled {
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel("\(MellowWidthClass(width: width).rawValue) \(Int(width.rounded())) \(typographyClass.rawValue)")
                .accessibilityIdentifier("mellowWidthClass")
        }
    }
}
#endif

extension View {
    /// Applies the width-adaptive font for an app-UI text role (ADR-063).
    func mellowFont(_ role: MellowTextRole, weight: Font.Weight? = nil, monospacedDigits: Bool = false) -> some View {
        modifier(MellowRoleFont(role: role, weight: weight, monospacedDigits: monospacedDigits))
    }

    /// Install once at the scene root.
    func mellowWidthClassRoot() -> some View {
        modifier(MellowWidthClassReader())
    }
}
