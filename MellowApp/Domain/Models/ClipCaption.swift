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

/// `작게 / 보통 / 크게`. Stable keys.
enum ClipCaptionSize: String, CaseIterable, Hashable, Sendable, Codable {
    case small, medium, large
}

struct ClipCaptionStyle: Hashable, Sendable, Codable {
    var font: ClipCaptionFont
    var color: ClipCaptionColor
    /// Nil = no outline (the text then gets a soft shadow).
    var stroke: ClipCaptionStrokeColor?
    var strokeWidth: ClipCaptionStrokeWidth
    var size: ClipCaptionSize

    /// A new caption: basic gothic, white, thin black outline, medium (the B-1 prototype default).
    static let standard = ClipCaptionStyle(font: .gothic, color: .white, stroke: .black, strokeWidth: .thin, size: .medium)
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
        return captions.allSatisfy { normalizedText($0.text) == $0.text && $0.placement.isValid }
    }

    /// The vertical slot for a new caption: the first B-1 candidate level not within 0.082 of an existing caption.
    static func newCaptionLevel(avoiding captions: [ClipCaption]) -> Double {
        let options = [0.5, 0.36, 0.64, 0.23, 0.76, 0.88, 0.13, 0.43, 0.57, 0.3, 0.7]
        return options.first { level in captions.allSatisfy { abs($0.placement.centerY - level) > 0.082 } } ?? 0.5
    }
}

/// The versioned persisted form of one Clip's caption list (an additive optional attribute: nil = no captions).
/// Decoding never turns unreadable or unknown-version content into an empty list.
struct ClipCaptionsEnvelope: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let captions: [ClipCaption]

    enum DecodingFailure: Error, Equatable { case unreadable, unsupportedVersion(Int), invalidContent }

    static func encode(_ captions: [ClipCaption]) throws -> Data? {
        guard !captions.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(ClipCaptionsEnvelope(version: currentVersion, captions: captions))
    }

    static func decode(_ data: Data?) throws(DecodingFailure) -> [ClipCaption] {
        guard let data else { return [] }
        struct VersionProbe: Decodable { let version: Int }
        guard let probe = try? JSONDecoder().decode(VersionProbe.self, from: data) else { throw .unreadable }
        guard probe.version == currentVersion else { throw .unsupportedVersion(probe.version) }
        guard let envelope = try? JSONDecoder().decode(ClipCaptionsEnvelope.self, from: data) else { throw .unreadable }
        guard !envelope.captions.isEmpty, ClipCaptionPolicy.isValid(envelope.captions) else { throw .invalidContent }
        return envelope.captions
    }
}
