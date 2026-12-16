import CoreGraphics
import CoreText
import Foundation
import UIKit

/// ADR-056 rendering contract: ONE resolution-independent layout of a Clip's captions on its final visible frame
/// (W × H, after the crop). Preview draws it over the cropped video; export will draw the same layout into its
/// frames. Everything scales from the approved B-1 prototype frame width (249.75): `u = W / 249.75`.
///
/// Coordinates are top-left / y-down (UIKit, SwiftUI `Canvas`). Not `Sendable` (holds Core Text lines): build and
/// draw on one context.
struct ClipCaptionLayout {
    /// The approved prototype frame width every constant is measured against.
    static let referenceWidth: CGFloat = 249.75
    /// Text is typeset once at this frame width (the 1080 × 1920 output) and scaled to the actual frame, so glyph
    /// metrics — which are not exactly linear in point size (optical sizes) — give the same proportions on every
    /// screen and in export.
    static let typesetWidth: CGFloat = 1080

    struct Line {
        let line: CTLine
        /// Baseline offset from the text block centre (typeset space, see `typesetScale`).
        let baselineY: CGFloat
        /// Horizontal draw offset: the line's ink is centred on the block centre.
        let drawX: CGFloat
        /// The glyph outlines (y-down, positioned relative to the block centre); nil glyphs (emoji) are skipped.
        let outline: CGPath
        /// UTF-16 offset of this line's paragraph in `caption.text` (Core Text run ranges are paragraph-relative).
        let textOffset: Int
    }

    /// One shaped Core Text run: the UTF-16 range of `caption.text` it draws and the face actually used
    /// (after Core Text's own fallback). Tests read this to prove which face drew which script.
    struct ShapedRun: Equatable {
        let range: NSRange
        let postScriptName: String
    }

    let caption: ClipCaption
    let frameSize: CGSize
    /// Frame points per typeset point.
    let typesetScale: CGFloat
    /// Font size and outline width in frame points.
    let fontSize: CGFloat
    let strokeWidth: CGFloat
    /// Lines in typeset space (`typesetWidth` wide frame).
    let lines: [Line]
    /// Half width / half height of the caption box (ink + outline + padding), points of `frameSize`.
    let boxHalfWidth: CGFloat
    let boxHalfHeight: CGFloat
    /// The allowed range of the normalized centre on each axis: `[minX, 1 − minX]`.
    let minX: CGFloat
    let minY: CGFloat
    /// The resolved box centre (points of `frameSize`).
    let center: CGPoint

    var unit: CGFloat { frameSize.width / Self.referenceWidth }
    var boxRect: CGRect {
        CGRect(x: center.x - boxHalfWidth, y: center.y - boxHalfHeight, width: 2 * boxHalfWidth, height: 2 * boxHalfHeight)
    }

    /// Where the caption can paint (frame points): the box plus room for a shadow blur; bounds the opacity layer.
    var compositingBounds: CGRect {
        boxRect.insetBy(dx: -(strokeWidth + 6 * unit), dy: -(strokeWidth + 6 * unit))
    }

    // MARK: Layout

    /// The placement-independent part of a layout (text, style, frame size): shaped once and reused while a caption
    /// is dragged and on every playback frame.
    private final class Shape {
        let typesetScale: CGFloat, fontSize: CGFloat, strokeWidth: CGFloat
        let lines: [Line]
        let boxHalfWidth: CGFloat, boxHalfHeight: CGFloat, minX: CGFloat, minY: CGFloat
        init(typesetScale: CGFloat, fontSize: CGFloat, strokeWidth: CGFloat, lines: [Line], boxHalfWidth: CGFloat,
             boxHalfHeight: CGFloat, minX: CGFloat, minY: CGFloat) {
            self.typesetScale = typesetScale; self.fontSize = fontSize; self.strokeWidth = strokeWidth; self.lines = lines
            self.boxHalfWidth = boxHalfWidth; self.boxHalfHeight = boxHalfHeight; self.minX = minX; self.minY = minY
        }
    }
    nonisolated(unsafe) private static let shapes: NSCache<NSString, Shape> = {
        let cache = NSCache<NSString, Shape>()
        cache.countLimit = 64
        return cache
    }()

    init(caption: ClipCaption, frameSize: CGSize, faces: ClipCaptionTypefaces = .approved) {
        self.caption = caption
        self.frameSize = frameSize
        let style = caption.style
        // Only the product face table is cached; a test table is always shaped afresh.
        let key = faces == .approved ? "\(caption.text)\u{0}\(style.font.rawValue)|\(style.color.rawValue)|\(style.stroke?.rawValue ?? "-")|\(style.strokeWidth.rawValue)|\(style.size.rawValue)|\(Double(frameSize.width))x\(Double(frameSize.height))" as NSString : nil
        let shape: Shape
        if let key, let hit = Self.shapes.object(forKey: key) {
            shape = hit
        } else {
            shape = Self.shape(text: caption.text, style: style, frameSize: frameSize, faces: faces)
            if let key { Self.shapes.setObject(shape, forKey: key) }
        }
        typesetScale = shape.typesetScale
        fontSize = shape.fontSize
        strokeWidth = shape.strokeWidth
        lines = shape.lines
        boxHalfWidth = shape.boxHalfWidth
        boxHalfHeight = shape.boxHalfHeight
        minX = shape.minX
        minY = shape.minY
        let width = Self.typesetWidth, height = max(frameSize.height, 1) / shape.typesetScale
        let placement = caption.placement
        let x = Self.target(half: shape.boxHalfWidth / shape.typesetScale, span: width, low: minX, anchor: placement.alignX) ?? CGFloat(placement.centerX)
        let y = Self.target(half: shape.boxHalfHeight / shape.typesetScale, span: height, low: minY, anchor: placement.alignY) ?? CGFloat(placement.centerY)
        center = CGPoint(x: min(max(x, minX), 1 - minX) * frameSize.width, y: min(max(y, minY), 1 - minY) * frameSize.height)
    }

    /// The faces Core Text actually used, run by run, with ranges in `caption.text`.
    var shapedRuns: [ShapedRun] {
        lines.flatMap { line in
            (CTLineGetGlyphRuns(line.line) as? [CTRun] ?? []).compactMap { run -> ShapedRun? in
                let attributes = CTRunGetAttributes(run) as NSDictionary
                guard let value = attributes[kCTFontAttributeName] else { return nil }
                let range = CTRunGetStringRange(run)
                return ShapedRun(range: NSRange(location: line.textOffset + range.location, length: range.length),
                                 postScriptName: CTFontCopyPostScriptName(value as! CTFont) as String)
            }
        }
    }

    private static func shape(text: String, style: ClipCaptionStyle, frameSize: CGSize, faces: ClipCaptionTypefaces) -> Shape {
        let scale = max(frameSize.width, 1) / Self.typesetWidth
        // Everything below is in typeset space; outputs are scaled back to the frame at the end.
        let width = Self.typesetWidth, height = max(frameSize.height, 1) / scale
        let unit = width / Self.referenceWidth
        var fontSize = 20.6 * Self.sizeFactor(style.size) * width / 300
        var typeset = Self.typeset(text, style: style, fontSize: fontSize, wrapWidth: 0.88 * width, faces: faces)
        while CGFloat(typeset.count) * fontSize * 1.36 > height * 0.31, fontSize > 11 * unit {
            fontSize = max(11 * unit, fontSize - 0.4 * unit)
            typeset = Self.typeset(text, style: style, fontSize: fontSize, wrapWidth: 0.88 * width, faces: faces)
        }
        let stroke = style.stroke == nil ? 0 : Self.strokeFactor(style.strokeWidth) * fontSize

        // Rows (prototype `placeText`): each line's ink is centred horizontally; vertical ink bounds give the box.
        let step = fontSize * 1.36
        struct Row { let line: CTLine; let ink: CGRect; let y: CGFloat; let outline: CGPath; let offset: Int }
        var rows: [Row] = []
        for (index, (line, offset)) in typeset.enumerated() {
            let (outline, hasUnoutlinedGlyphs) = Self.outline(of: line)
            var ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            if hasUnoutlinedGlyphs {
                // Colour emoji have no outline: their typographic box stands in for the ink.
                ink = ink.isNull || ink.isEmpty ? CTLineGetBoundsWithOptions(line, .excludeTypographicLeading)
                    : ink.union(CTLineGetBoundsWithOptions(line, .excludeTypographicLeading))
            }
            let ascent = ink.isNull || ink.isEmpty ? 0 : ink.maxY, descent = ink.isNull || ink.isEmpty ? 0 : -ink.minY
            rows.append(Row(line: line, ink: ink, y: CGFloat(index) * step + (ascent - descent) * 0.5, outline: outline, offset: offset))
        }
        let inked = rows.filter { !$0.ink.isNull && !$0.ink.isEmpty }
        let half = inked.map { $0.ink.width / 2 + stroke / 2 }.max() ?? 0
        let top = inked.map { $0.y - $0.ink.maxY - stroke / 2 }.min() ?? 0
        let bottom = inked.map { $0.y - $0.ink.minY + stroke / 2 }.max() ?? 0
        let middle = (top + bottom) / 2
        let lines = rows.map { row in
            let drawX = row.ink.isNull || row.ink.isEmpty ? 0 : -row.ink.midX
            let baseline = row.y - middle
            var place = CGAffineTransform(translationX: drawX, y: baseline)
            return Line(line: row.line, baselineY: baseline, drawX: drawX, outline: row.outline.copy(using: &place) ?? row.outline,
                        textOffset: row.offset)
        }

        let boxHalfWidth = max(18 * unit, half + 7 * unit), boxHalfHeight = (bottom - top) / 2 + 5 * unit
        let minX = min(0.5, (boxHalfWidth + 3 * unit) / width), minY = min(0.5, (boxHalfHeight + 7 * unit) / height)
        return Shape(typesetScale: scale, fontSize: fontSize * scale, strokeWidth: stroke * scale, lines: lines,
                     boxHalfWidth: boxHalfWidth * scale, boxHalfHeight: boxHalfHeight * scale, minX: minX, minY: minY)
    }

    /// The normalized centre that puts the box's `anchor` edge (or centre) on the frame's centreline, when allowed.
    static func target(half: CGFloat, span: CGFloat, low: CGFloat, anchor: ClipCaptionAnchor?) -> CGFloat? {
        guard let anchor else { return nil }
        let value = 0.5 - CGFloat(anchor.sign) * half / span
        return value >= low - 1e-7 && value <= 1 - low + 1e-7 ? value : nil
    }

    static func sizeFactor(_ size: ClipCaptionSize) -> CGFloat {
        switch size {
        case .small: 0.86
        case .medium: 1.25
        case .large: 1.96
        }
    }

    static func strokeFactor(_ width: ClipCaptionStrokeWidth) -> CGFloat {
        switch width {
        case .thin: 0.079
        case .regular: 0.146
        case .thick: 0.22
        }
    }

    // MARK: Colours

    static func color(_ color: ClipCaptionColor) -> CGColor {
        switch color {
        case .white: rgb(0xFFFFFF)
        case .black: rgb(0x16161B)
        case .yellow: rgb(0xFFE270)
        case .apricot: rgb(0xFFAF72)
        case .pink: rgb(0xFF9FBD)
        case .mint: rgb(0xB2F3CF)
        case .sky: rgb(0x90D8FF)
        case .lavender: rgb(0xD3B7FF)
        }
    }

    static func color(_ stroke: ClipCaptionStrokeColor) -> CGColor {
        switch stroke {
        case .black: rgb(0x101114)
        case .white: rgb(0xFFFFFF)
        case .yellow: rgb(0xFFE270)
        case .orange: rgb(0xFF936F)
        case .pink: rgb(0xFF9FBD)
        case .mint: rgb(0xB2F3CF)
        case .sky: rgb(0x90D8FF)
        case .lavender: rgb(0xD3B7FF)
        }
    }

    static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    // MARK: Typesetting

    /// Lines of `text` with the UTF-16 offset of their paragraph: explicit line breaks kept (each newline character
    /// ends a paragraph), each paragraph resolved into its faces (`ClipCaptionTypography`) and wrapped at
    /// `wrapWidth` (words first, then grapheme clusters for an unbreakable run — Core Text's line breaking).
    private static func typeset(_ text: String, style: ClipCaptionStyle, fontSize: CGFloat, wrapWidth: CGFloat,
                                faces: ClipCaptionTypefaces) -> [(CTLine, Int)] {
        let colour: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor(cgColor: color(style.color))]
        var lines: [(CTLine, Int)] = []
        for (paragraph, offset) in paragraphs(text) {
            let string = ClipCaptionTypography.attributed(paragraph, font: style.font, size: fontSize, faces: faces, extra: colour)
            guard string.length > 0 else {
                lines.append((CTLineCreateWithAttributedString(string), offset))
                continue
            }
            let typesetter = CTTypesetterCreateWithAttributedString(string)
            var start = 0
            while start < string.length {
                var count = CTTypesetterSuggestLineBreak(typesetter, start, Double(wrapWidth))
                if count <= 0 { count = CTTypesetterSuggestClusterBreak(typesetter, start, Double(wrapWidth)) }
                count = max(count, 1)
                let range = CFRange(location: start, length: count)
                // A wrapped line's trailing whitespace has no ink, so it never shifts the centring.
                lines.append((CTTypesetterCreateLine(typesetter, range), offset))
                start += count
            }
        }
        return lines
    }

    /// `text` split at every newline character (as `components(separatedBy: .newlines)`), with UTF-16 offsets.
    private static func paragraphs(_ text: String) -> [(String, Int)] {
        let units = Array(text.utf16)
        var result: [(String, Int)] = []
        var start = 0
        for (index, unit) in units.enumerated() where [0x0A, 0x0B, 0x0C, 0x0D, 0x85, 0x2028, 0x2029].contains(unit) {
            result.append((String(decoding: units[start..<index], as: UTF16.self), start))
            start = index + 1
        }
        result.append((String(decoding: units[start...], as: UTF16.self), start))
        return result
    }

    /// The glyph outlines of `line` with its baseline origin at zero (y-down); glyphs without an outline (colour
    /// emoji) are left out — they are drawn, unstroked, by `CTLineDraw` — and reported.
    private static func outline(of line: CTLine) -> (CGPath, Bool) {
        let origin = CGPoint.zero
        var unoutlined = false
        let path = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName] else { continue }
            let font = value as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for index in 0..<count {
                guard let glyph = CTFontCreatePathForGlyph(font, glyphs[index], nil) else {
                    // A space has no outline and no ink; a glyph with a visible box but no outline is a bitmap.
                    var glyph = glyphs[index], box = CGRect.zero
                    CTFontGetBoundingRectsForGlyphs(font, .default, &glyph, &box, 1)
                    if box.width > 0 && box.height > 0 { unoutlined = true }
                    continue
                }
                let transform = CGAffineTransform(translationX: origin.x + positions[index].x, y: origin.y - positions[index].y)
                    .scaledBy(x: 1, y: -1)
                path.addPath(glyph, transform: transform)
            }
        }
        return (path, unoutlined)
    }

    // MARK: Drawing

    /// Draws the caption into a top-left / y-down context whose user space is the frame (`frameSize` points).
    func draw(in context: CGContext) {
        guard !lines.isEmpty else { return }
        context.saveGState()
        defer { context.restoreGState() }
        // ADR-056 Revision 2: opacity fades the caption as ONE group (outline or shadow, fill, emoji), so the
        // overlap of fill and outline is not double-blended. Fully opaque captions skip the layer: identical output.
        let opacity = caption.style.opacity
        if opacity < ClipCaptionOpacity.full {
            context.setAlpha(CGFloat(opacity) / CGFloat(ClipCaptionOpacity.full))
            context.beginTransparencyLayer(in: compositingBounds, auxiliaryInfo: nil)
        }
        defer { if opacity < ClipCaptionOpacity.full { context.endTransparencyLayer() } }
        // Shadows are specified in base (device) space, which is y-up and unscaled: convert from frame points.
        let device = hypot(context.ctm.a, context.ctm.b)
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: typesetScale, y: typesetScale)
        if let stroke = caption.style.stroke, strokeWidth > 0 {
            context.saveGState()
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.setLineWidth(strokeWidth / typesetScale)
            context.setStrokeColor(Self.color(stroke))
            for line in lines {
                context.addPath(line.outline)
            }
            context.strokePath()
            context.restoreGState()
        } else {
            // A soft shadow 1u below the text (negative = down in y-up device space), blur 3.5u.
            context.setShadow(offset: CGSize(width: 0, height: -unit * device), blur: 3.5 * unit * device,
                              color: Self.rgb(0x141109, alpha: 0x80 / 255))
        }
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        for line in lines {
            context.textPosition = CGPoint(x: line.drawX, y: line.baselineY)
            CTLineDraw(line.line, context)
        }
    }
}

/// ADR-056 guide and snapping math (prototype `guideAxis`): along one axis, the box's start edge, centre and end
/// edge may sit on the frame's centreline. Pure values in points of the frame; the view only feeds the finger.
enum ClipCaptionAlignment {
    struct Result: Equatable {
        /// Normalized centre (0…1) after snapping and clamping.
        let value: CGFloat
        /// The edge on the centreline, if any (shows the guide).
        let anchor: ClipCaptionAnchor?
    }

    /// `goal` (normalized centre the finger asks for) snapped toward the nearest centreline contact.
    /// `held` keeps the current contact until the finger leaves its (wider) release zone — gentle, no jitter.
    static func resolve(goal: CGFloat, half: CGFloat, span: CGFloat, low: CGFloat, held: ClipCaptionAnchor?) -> Result {
        let raw = min(max(goal, low), 1 - low)
        func contact(_ anchor: ClipCaptionAnchor) -> (anchor: ClipCaptionAnchor, at: CGFloat, distance: CGFloat)? {
            guard let at = ClipCaptionLayout.target(half: half, span: span, low: low, anchor: anchor) else { return nil }
            return (anchor, at, abs(raw - at) * span)
        }
        let entry = min(5, half * 0.38), release = min(9, half * 0.58)
        if let held, let prior = contact(held), prior.distance <= release + 1e-7 {
            return Result(value: prior.at, anchor: held)
        }
        let nearest = [ClipCaptionAnchor.centre, .start, .end].compactMap(contact).min { $0.distance < $1.distance }
        if let nearest, nearest.distance <= entry + 1e-7 { return Result(value: nearest.at, anchor: nearest.anchor) }
        return Result(value: raw, anchor: nil)
    }

    /// The placement after dragging the box centre to `point` (frame points), with gentle snapping.
    static func placement(dragging layout: ClipCaptionLayout, to point: CGPoint, held: ClipCaptionPlacement) -> ClipCaptionPlacement {
        let size = layout.frameSize
        let x = resolve(goal: point.x / max(size.width, 1), half: layout.boxHalfWidth, span: size.width, low: layout.minX, held: held.alignX)
        let y = resolve(goal: point.y / max(size.height, 1), half: layout.boxHalfHeight, span: size.height, low: layout.minY, held: held.alignY)
        return ClipCaptionPlacement(centerX: Double(x.value), centerY: Double(y.value), alignX: x.anchor, alignY: y.anchor)
    }
}
