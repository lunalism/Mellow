import Foundation

/// Phase 7 Simple Clip Text (B-1, owner-approved 2026-12-16): one independent caption of one Clip. A Clip holds an
/// ordered list of them (zero, one or many). Every caption is shown for the Clip's whole effective (trimmed) duration,
/// placed on the Clip's final visible 9:16 frame — the frame after the crop, so zooming or moving the source behind it
/// never scales or moves the caption. Metadata only: no media is touched.
struct ClipCaption: Identifiable, Hashable, Sendable, Codable {
    let id: UUID
    /// Never empty or whitespace-only (validated by `ClipCaptionPolicy.normalizedText`).
    let text: String
    let style: ClipCaptionStyle
    let placement: ClipCaptionPlacement

    init(id: UUID = UUID(), text: String, style: ClipCaptionStyle = .standard, placement: ClipCaptionPlacement = .centre) {
        self.id = id
        self.text = text
        self.style = style
        self.placement = placement
    }

    func with(text: String? = nil, style: ClipCaptionStyle? = nil, placement: ClipCaptionPlacement? = nil) -> ClipCaption {
        ClipCaption(id: id, text: text ?? self.text, style: style ?? self.style, placement: placement ?? self.placement)
    }

    /// The same caption under a fresh identity (`이전 클립 자막 복사`: a deep copy with no live linkage).
    func copiedWithNewIdentity() -> ClipCaption {
        ClipCaption(id: UUID(), text: text, style: style, placement: placement)
    }
}

/// The five B-1 looks. Stable keys: persisted, never renamed.
enum ClipCaptionFont: String, CaseIterable, Hashable, Sendable, Codable {
    case gothic, rounded, serif, handwriting, boldGothic
}

/// The eight B-1 text colours. Stable keys.
enum ClipCaptionColor: String, CaseIterable, Hashable, Sendable, Codable {
    case white, black, yellow, apricot, pink, mint, sky, lavender
}

/// The B-1 outline colours (`윤곽선`); "off" is a nil stroke. Stable keys.
enum ClipCaptionStrokeColor: String, CaseIterable, Hashable, Sendable, Codable {
    case black, white, yellow, orange, pink, mint, sky, lavender
}

/// `얇게 / 보통 / 두껍게`. Stable keys.
enum ClipCaptionStrokeWidth: String, CaseIterable, Hashable, Sendable, Codable {
    case thin, regular, thick
}

/// `글자 크기` (ADR-056 Revision 4): a continuous position on the size slider, 0…1000. The reference marks
/// `작게 / 보통 / 크게 / 최대` sit at 0 / 280 / 580 / 1000; the first three reproduce the original B-1 presets exactly
/// and keep their stable persisted keys, `최대` fills the frame. Never pixels: the layout resolves the level against
/// the frame, so `최대` keeps its meaning when the text, font or outline changes.
struct ClipCaptionSize: Hashable, Sendable, Comparable {
    static let range = 0...1000
    let level: Int

    init(level: Int) {
        self.level = min(max(level, Self.range.lowerBound), Self.range.upperBound)
    }

    static let small = ClipCaptionSize(level: 0)
    static let medium = ClipCaptionSize(level: 280)
    static let large = ClipCaptionSize(level: 580)
    static let maximum = ClipCaptionSize(level: 1000)
    /// The four reference marks, in slider order.
    static let marks: [ClipCaptionSize] = [.small, .medium, .large, .maximum]

    /// The original B-1 presets and their persisted keys (unchanged since version 1).
    enum Preset: String, CaseIterable, Sendable { case small, medium, large }

    init(_ preset: Preset) {
        switch preset {
        case .small: self = .small
        case .medium: self = .medium
        case .large: self = .large
        }
    }

    /// The preset this level is exactly, if any: only these are representable in version 1 / 2 lists.
    var preset: Preset? {
        switch level {
        case Self.small.level: .small
        case Self.medium.level: .medium
        case Self.large.level: .large
        default: nil
        }
    }

    var isMaximum: Bool { level == Self.maximum.level }

    static func < (lhs: ClipCaptionSize, rhs: ClipCaptionSize) -> Bool { lhs.level < rhs.level }
}

struct ClipCaptionStyle: Hashable, Sendable, Codable {
    var font: ClipCaptionFont
    var color: ClipCaptionColor
    /// Nil = no outline (the text then gets a soft shadow).
    var stroke: ClipCaptionStrokeColor?
    var strokeWidth: ClipCaptionStrokeWidth
    var size: ClipCaptionSize
    /// Whole-caption opacity in percent (`불투명도`, ADR-056 Revision 2): applied once to the composited caption (fill,
    /// outline or shadow together), never to geometry. `ClipCaptionOpacity.range`, default 100.
    var opacity: Int

    init(font: ClipCaptionFont, color: ClipCaptionColor, stroke: ClipCaptionStrokeColor?, strokeWidth: ClipCaptionStrokeWidth,
         size: ClipCaptionSize, opacity: Int = ClipCaptionOpacity.full) {
        self.font = font
        self.color = color
        self.stroke = stroke
        self.strokeWidth = strokeWidth
        self.size = size
        self.opacity = opacity
    }

    /// A new caption: basic gothic, white, thin black outline, medium, fully opaque (the B-1 prototype default).
    static let standard = ClipCaptionStyle(font: .gothic, color: .white, stroke: .black, strokeWidth: .thin, size: .medium)

    private enum CodingKeys: String, CodingKey { case font, color, stroke, strokeWidth, size, sizeLevel, opacity }

    /// A stored style without `opacity` (every caption saved before Revision 2) is fully opaque. The size is either a
    /// preset key (`size`, every list before Revision 4) or a slider level (`sizeLevel`, version 3) — exactly one.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        font = try container.decode(ClipCaptionFont.self, forKey: .font)
        color = try container.decode(ClipCaptionColor.self, forKey: .color)
        stroke = try container.decodeIfPresent(ClipCaptionStrokeColor.self, forKey: .stroke)
        strokeWidth = try container.decode(ClipCaptionStrokeWidth.self, forKey: .strokeWidth)
        let key = try container.decodeIfPresent(String.self, forKey: .size)
        let level = try container.decodeIfPresent(Int.self, forKey: .sizeLevel)
        switch (key, level) {
        case let (key?, nil):
            guard let preset = ClipCaptionSize.Preset(rawValue: key) else {
                throw DecodingError.dataCorruptedError(forKey: .size, in: container, debugDescription: "unknown size")
            }
            size = ClipCaptionSize(preset)
        case let (nil, level?):
            guard ClipCaptionSize.range.contains(level) else {
                throw DecodingError.dataCorruptedError(forKey: .sizeLevel, in: container, debugDescription: "size level out of range")
            }
            size = ClipCaptionSize(level: level)
        default:
            throw DecodingError.dataCorruptedError(forKey: .size, in: container, debugDescription: "exactly one of size / sizeLevel")
        }
        opacity = try container.decodeIfPresent(Int.self, forKey: .opacity) ?? ClipCaptionOpacity.full
    }

    /// Full opacity is not written and a preset size keeps its key, so a caption that the earlier revisions could
    /// already express keeps their exact encoding; only a slider level between or past the presets is `sizeLevel`.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(font, forKey: .font)
        try container.encode(color, forKey: .color)
        try container.encodeIfPresent(stroke, forKey: .stroke)
        try container.encode(strokeWidth, forKey: .strokeWidth)
        if let preset = size.preset {
            try container.encode(preset.rawValue, forKey: .size)
        } else {
            try container.encode(size.level, forKey: .sizeLevel)
        }
        if opacity != ClipCaptionOpacity.full { try container.encode(opacity, forKey: .opacity) }
    }

    /// The lowest caption-list version that can express this style.
    var requiredVersion: Int {
        if size.preset == nil { return 3 }
        return opacity == ClipCaptionOpacity.full ? 1 : 2
    }
}

/// `불투명도` (owner-approved 2026-12-16): 10–100 %, 1 % steps, default 100 %.
enum ClipCaptionOpacity {
    static let full = 100
    static let minimum = 10
    static let range = minimum...full

    static func clamped(_ value: Double) -> Int {
        guard value.isFinite else { return full }
        return min(max(Int(value.rounded()), minimum), full)
    }
}

/// Which part of the caption box sits on the frame's centreline along one axis: its leading / top edge (`start`),
/// its centre, or its trailing / bottom edge (`end`). Kept with the position so a change of text or style keeps a
/// valid centre or edge alignment.
enum ClipCaptionAnchor: String, Hashable, Sendable, Codable {
    case start, centre, end

    /// The prototype's edge sign: -1 start, 0 centre, +1 end.
    var sign: Double {
        switch self {
        case .start: -1
        case .centre: 0
        case .end: 1
        }
    }

    init?(sign: Int) {
        switch sign {
        case -1: self = .start
        case 0: self = .centre
        case 1: self = .end
        default: return nil
        }
    }
}

/// Resolution-independent position on the final visible frame: the caption box centre as a fraction of the frame
/// width / height (0...1), plus the optional centreline alignment on each axis. Never device points.
struct ClipCaptionPlacement: Hashable, Sendable, Codable {
    var centerX: Double
    var centerY: Double
    var alignX: ClipCaptionAnchor?
    var alignY: ClipCaptionAnchor?

    static let centre = ClipCaptionPlacement(centerX: 0.5, centerY: 0.5, alignX: .centre, alignY: .centre)

    /// `위치` quick positions `위 / 가운데 / 아래`: horizontally centred, at the B-1 levels.
    static let quickLevels: [Double] = [0.155, 0.5, 0.832]

    static func quick(_ index: Int) -> ClipCaptionPlacement {
        let level = quickLevels[min(max(index, 0), quickLevels.count - 1)]
        return ClipCaptionPlacement(centerX: 0.5, centerY: level, alignX: .centre, alignY: index == 1 ? .centre : nil)
    }

    var isValid: Bool {
        centerX.isFinite && centerY.isFinite && (0...1).contains(centerX) && (0...1).contains(centerY)
    }
}

enum ClipCaptionPolicy {
    /// A technical bound on one caption (grapheme clusters) so a pasted essay cannot bloat metadata or rendering.
    static let maximumLength = 200

    /// The caption text as stored: surrounding whitespace and newlines trimmed; nil when nothing remains (no empty
    /// or whitespace-only caption is ever stored). Inner line breaks and every grapheme (emoji, Hangul, Kana) stay.
    static func normalizedText(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.count > maximumLength ? String(trimmed.prefix(maximumLength)) : trimmed
    }

    /// A stored caption list is valid: unique identities, non-empty normalized text, finite in-range placement.
    static func isValid(_ captions: [ClipCaption]) -> Bool {
        guard Set(captions.map(\.id)).count == captions.count else { return false }
        return captions.allSatisfy {
            normalizedText($0.text) == $0.text && $0.placement.isValid && ClipCaptionOpacity.range.contains($0.style.opacity)
        }
    }

    /// The vertical slot for a new caption: the first B-1 candidate level not within 0.082 of an existing caption.
    static func newCaptionLevel(avoiding captions: [ClipCaption]) -> Double {
        let options = [0.5, 0.36, 0.64, 0.23, 0.76, 0.88, 0.13, 0.43, 0.57, 0.3, 0.7]
        return options.first { level in captions.allSatisfy { abs($0.placement.centerY - level) > 0.082 } } ?? 0.5
    }
}

/// The versioned persisted form of one Clip's caption list (an additive optional attribute: nil = no captions).
/// Decoding never turns unreadable or unknown-version content into an empty list.
///
/// Version 1: the B-1 fields. Version 2 (ADR-056 Revision 2) adds the optional per-caption `opacity`; version 3
/// (Revision 4) adds `sizeLevel` for a size off the three presets. A list is written at the lowest version that can
/// express every caption, so lists the earlier revisions could already write keep their exact bytes, and an older
/// build refuses (never silently flattens) a list that uses a newer field.
struct ClipCaptionsEnvelope: Codable, Equatable, Sendable {
    static let baseVersion = 1
    static let currentVersion = 3
    static let supportedVersions = baseVersion...currentVersion

    let version: Int
    let captions: [ClipCaption]

    enum DecodingFailure: Error, Equatable { case unreadable, unsupportedVersion(Int), invalidContent }

    static func encode(_ captions: [ClipCaption]) throws -> Data? {
        guard !captions.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let version = captions.map(\.style.requiredVersion).max() ?? baseVersion
        return try encoder.encode(ClipCaptionsEnvelope(version: version, captions: captions))
    }

    static func decode(_ data: Data?) throws(DecodingFailure) -> [ClipCaption] {
        guard let data else { return [] }
        struct VersionProbe: Decodable { let version: Int }
        guard let probe = try? JSONDecoder().decode(VersionProbe.self, from: data) else { throw .unreadable }
        guard supportedVersions.contains(probe.version) else { throw .unsupportedVersion(probe.version) }
        guard let envelope = try? JSONDecoder().decode(ClipCaptionsEnvelope.self, from: data) else { throw .unreadable }
        guard !envelope.captions.isEmpty, ClipCaptionPolicy.isValid(envelope.captions) else { throw .invalidContent }
        // A field newer than the list's version is not trustworthy content (version 1 never carried opacity, versions
        // 1 and 2 never carried a size level).
        if envelope.captions.contains(where: { $0.style.requiredVersion > envelope.version }) {
            throw .invalidContent
        }
        return envelope.captions
    }
}
