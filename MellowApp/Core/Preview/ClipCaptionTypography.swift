import CoreGraphics
import CoreText
import Foundation
import SwiftUI
import UIKit

/// ADR-056 Revision 1: the bundled caption faces. Each of the five style IDs pairs a Korean face (Hangul, Latin,
/// ordinary digits) with a Japanese face (kana, Japanese marks, Han). Every place that shows caption text — the
/// preview and playback layout, the font and size tiles and the caption-list badge — resolves through here, so a
/// style looks the same everywhere. Pure value logic; Core Text fonts are cached (thread-safe).
struct ClipCaptionTypeface: Equatable, Sendable {
    /// PostScript names of the two registered faces (`UIAppFonts`, `CaptionFonts/…`).
    let koreanLatin: String
    let japanese: String
    /// Optical size starting points (owner-approved `previewScale`), relative to the style's point size.
    let koreanScale: CGFloat
    let latinScale: CGFloat
    let japaneseScale: CGFloat
}

/// The face table for the five style IDs. `approved` is the product table; tests pass others (negative controls).
struct ClipCaptionTypefaces: Equatable, Sendable {
    let gothic: ClipCaptionTypeface
    let rounded: ClipCaptionTypeface
    let serif: ClipCaptionTypeface
    let handwriting: ClipCaptionTypeface
    let boldGothic: ClipCaptionTypeface

    subscript(font: ClipCaptionFont) -> ClipCaptionTypeface {
        switch font {
        case .gothic: gothic
        case .rounded: rounded
        case .serif: serif
        case .handwriting: handwriting
        case .boldGothic: boldGothic
        }
    }

    static let approved = ClipCaptionTypefaces(
        gothic: ClipCaptionTypeface(koreanLatin: "GothicA1-Medium", japanese: "ZenKakuGothicNew-Medium",
                                    koreanScale: 1, latinScale: 1.01, japaneseScale: 0.99),
        rounded: ClipCaptionTypeface(koreanLatin: "Dongle-Bold", japanese: "ZenMaruGothic-Bold",
                                     koreanScale: 1.62, latinScale: 1.74, japaneseScale: 0.99),
        serif: ClipCaptionTypeface(koreanLatin: "NanumMyeongjoBold", japanese: "ZenOldMincho-SemiBold",
                                   koreanScale: 0.98, latinScale: 1.04, japaneseScale: 1.02),
        handwriting: ClipCaptionTypeface(koreanLatin: "NanumPen-Regular", japanese: "ZenKurenaido-Regular",
                                         koreanScale: 1.32, latinScale: 1.34, japaneseScale: 1.06),
        boldGothic: ClipCaptionTypeface(koreanLatin: "GothicA1-Black", japanese: "ZenKakuGothicNew-Black",
                                        koreanScale: 0.96, latinScale: 0.98, japaneseScale: 0.98))
}

enum ClipCaptionTypography {
    /// What one grapheme cluster is, for face selection. Never changes the text.
    enum Script: Equatable {
        case hangul, latin, digit, japanese
        /// Emoji sequences: drawn by the system emoji face at the style's base size, never split.
        case emoji
        /// Letters of other scripts (Cyrillic, Thai, …): the Korean face with local system fallback.
        case otherLetter
        /// Spaces, punctuation and symbols: they take the face of the surrounding text.
        case neutral
    }

    /// The face group a resolved run uses.
    enum Group: Equatable {
        case koreanLatin, japanese
    }

    struct Run: Equatable {
        /// UTF-16 range in the text that was resolved.
        let range: NSRange
        let group: Group
        let scale: CGFloat
        /// BCP 47 language for Core Text's fallback choice.
        let language: String?
    }

    // MARK: Classification

    static func script(of character: Character) -> Script {
        let scalars = character.unicodeScalars
        guard let first = scalars.first else { return .neutral }
        if isEmoji(character) { return .emoji }
        let v = first.value
        if isHangul(v) { return .hangul }
        if isJapanese(v) { return .japanese }
        if v >= 0x30 && v <= 0x39 { return .digit }
        if isLatin(v) { return .latin }
        if first.properties.isAlphabetic { return .otherLetter }
        return .neutral
    }

    private static func isEmoji(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard let first = scalars.first else { return false }
        if first.properties.isEmojiPresentation { return true }
        // Variation selector 16, a keycap, or a joined sequence makes an emoji presentation.
        return scalars.contains { $0.value == 0xFE0F || $0.value == 0x20E3 }
            || (scalars.contains { $0.value == 0x200D } && scalars.contains { $0.properties.isEmojiPresentation })
    }

    private static func isHangul(_ v: UInt32) -> Bool {
        (0x1100...0x11FF).contains(v) || (0x3130...0x318F).contains(v) || (0xA960...0xA97F).contains(v)
            || (0xAC00...0xD7AF).contains(v) || (0xD7B0...0xD7FF).contains(v) || (0xFFA0...0xFFDC).contains(v)
    }

    /// Kana, Japanese iteration and length marks, and Han (the Japanese face in the three-language design).
    private static func isJapanese(_ v: UInt32) -> Bool {
        if v == 0x30FB { return false } // katakana middle dot: punctuation, follows its surroundings
        return (0x3040...0x309F).contains(v) || (0x30A0...0x30FF).contains(v) || (0x31F0...0x31FF).contains(v)
            || (0xFF66...0xFF9F).contains(v) || (0x1AFF0...0x1B16F).contains(v)
            || v == 0x3005 || v == 0x3006 || v == 0x3007 || v == 0x303B
            || (0x2E80...0x2FDF).contains(v) || (0x3400...0x4DBF).contains(v) || (0x4E00...0x9FFF).contains(v)
            || (0xF900...0xFAFF).contains(v) || (0x20000...0x323AF).contains(v)
    }

    private static func isLatin(_ v: UInt32) -> Bool {
        (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v)
            || ((0xC0...0x24F).contains(v) && v != 0xD7 && v != 0xF7)
            || (0x1E00...0x1EFF).contains(v) || (0x2C60...0x2C7F).contains(v) || (0xA720...0xA7FF).contains(v)
            || (0xAB30...0xAB6F).contains(v) || (0xFF21...0xFF3A).contains(v) || (0xFF41...0xFF5A).contains(v)
    }

    // MARK: Runs

    /// The face runs of one paragraph, in whole grapheme clusters. Neutral clusters take the face of the preceding
    /// text (else the following text, else the Korean face at the Latin scale).
    static func runs(_ text: String, typeface: ClipCaptionTypeface) -> [Run] {
        struct Cluster { let range: NSRange; let script: Script }
        var clusters: [Cluster] = []
        var offset = 0
        for character in text {
            let length = character.utf16.count
            clusters.append(Cluster(range: NSRange(location: offset, length: length), script: script(of: character)))
            offset += length
        }
        func isText(_ script: Script) -> Bool { script != .neutral && script != .emoji }
        func assignment(_ script: Script) -> (Group, CGFloat, String?) {
            switch script {
            case .hangul: (.koreanLatin, typeface.koreanScale, "ko")
            case .latin, .digit, .otherLetter: (.koreanLatin, typeface.latinScale, nil)
            case .japanese: (.japanese, typeface.japaneseScale, "ja")
            case .emoji: (.koreanLatin, 1, nil)
            case .neutral: (.koreanLatin, typeface.latinScale, nil)
            }
        }
        var resolved: [(NSRange, Group, CGFloat, String?)] = []
        for (index, cluster) in clusters.enumerated() {
            var source = cluster.script
            if source == .neutral {
                let before = clusters[..<index].last { isText($0.script) }
                let after = clusters[(index + 1)...].first { isText($0.script) }
                source = before?.script ?? after?.script ?? .neutral
            }
            let (group, scale, language) = assignment(source)
            if let last = resolved.last, last.1 == group, last.2 == scale, last.3 == language,
               NSMaxRange(last.0) == cluster.range.location {
                resolved[resolved.count - 1].0 = NSRange(location: last.0.location, length: last.0.length + cluster.range.length)
            } else {
                resolved.append((cluster.range, group, scale, language))
            }
        }
        return resolved.map { Run(range: $0.0, group: $0.1, scale: $0.2, language: $0.3) }
    }

    /// `text` with each run in its face at `size × scale`. `extra` attributes (colour) apply to the whole string.
    static func attributed(_ text: String, font: ClipCaptionFont, size: CGFloat, faces: ClipCaptionTypefaces = .approved,
                           extra: [NSAttributedString.Key: Any] = [:]) -> NSAttributedString {
        let typeface = faces[font]
        let string = NSMutableAttributedString(string: text, attributes: extra)
        for run in runs(text, typeface: typeface) {
            let name = run.group == .japanese ? typeface.japanese : typeface.koreanLatin
            string.addAttribute(.font, value: ctFont(name, size: size * run.scale), range: run.range)
            if let language = run.language {
                string.addAttribute(NSAttributedString.Key(kCTLanguageAttributeName as String), value: language, range: run.range)
            }
        }
        return string
    }

    /// The same resolution for SwiftUI `Text` (style tiles).
    static func swiftUIText(_ text: String, font: ClipCaptionFont, size: CGFloat, faces: ClipCaptionTypefaces = .approved) -> AttributedString {
        let typeface = faces[font]
        let ns = text as NSString
        var result = AttributedString()
        for run in runs(text, typeface: typeface) {
            var piece = AttributedString(ns.substring(with: run.range))
            let name = run.group == .japanese ? typeface.japanese : typeface.koreanLatin
            piece.font = Font(ctFont(name, size: size * run.scale) as UIFont)
            result += piece
        }
        return result
    }

    // MARK: Fonts

    private final class FontBox { let font: CTFont; init(_ font: CTFont) { self.font = font } }
    nonisolated(unsafe) private static let fonts: NSCache<NSString, FontBox> = {
        let cache = NSCache<NSString, FontBox>()
        cache.countLimit = 96
        return cache
    }()

    /// A registered face by PostScript name (cached; `NSCache` is thread-safe).
    static func ctFont(_ postScriptName: String, size: CGFloat) -> CTFont {
        let key = "\(postScriptName)|\(Double(size))" as NSString
        if let hit = fonts.object(forKey: key) { return hit.font }
        let font = CTFontCreateWithName(postScriptName as CFString, size, nil)
        fonts.setObject(FontBox(font), forKey: key)
        return font
    }

    /// True when every face of `faces` is registered (its PostScript name resolves to itself, not a substitute).
    static func isRegistered(_ postScriptName: String) -> Bool {
        CTFontCopyPostScriptName(CTFontCreateWithName(postScriptName as CFString, 12, nil)) as String == postScriptName
    }

    // MARK: Caption-list badge

    /// The row badge: chosen from the first supported letter (leading punctuation, emoji and digits skipped).
    enum Badge: String, Equatable, CaseIterable {
        case hangul = "가"
        case latin = "Aa"
        case japanese = "あ"
        case digits = "12"

        var group: Group { self == .japanese ? .japanese : .koreanLatin }
    }

    static func badge(for text: String) -> Badge {
        var sawDigit = false
        for character in text {
            switch script(of: character) {
            case .hangul: return .hangul
            case .latin: return .latin
            case .japanese: return .japanese
            case .digit: sawDigit = true
            case .emoji, .neutral, .otherLetter: continue
            }
        }
        return sawDigit ? .digits : .latin
    }

    /// The badge glyphs in the caption's face, at the badge size and the face's optical scale.
    static func badgeFont(_ badge: Badge, font: ClipCaptionFont, size: CGFloat, faces: ClipCaptionTypefaces = .approved) -> UIFont {
        let typeface = faces[font]
        let scale: CGFloat = switch badge {
        case .hangul: typeface.koreanScale
        case .latin, .digits: typeface.latinScale
        case .japanese: typeface.japaneseScale
        }
        let name = badge.group == .japanese ? typeface.japanese : typeface.koreanLatin
        return ctFont(name, size: size * scale) as UIFont
    }
}
