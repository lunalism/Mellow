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
    /// Half width / half height of what is actually painted: glyph ink plus the whole visible outline (no padding, no
    /// selection box), points of `frameSize`. `최대` makes one of them reach the frame's half size.
    let contentHalfWidth: CGFloat
    let contentHalfHeight: CGFloat
    /// The allowed range of the normalized centre on each axis: `[minX, 1 − minX]`.
    let minX: CGFloat
    let minY: CGFloat
    /// The resolved box centre (points of `frameSize`).
    let center: CGPoint

    var unit: CGFloat { frameSize.width / Self.referenceWidth }
    var boxRect: CGRect {
        CGRect(x: center.x - boxHalfWidth, y: center.y - boxHalfHeight, width: 2 * boxHalfWidth, height: 2 * boxHalfHeight)
    }

    /// The selection box as shown: a box that outgrows the frame (a caption near `최대`) is kept on screen.
    var visibleBoxRect: CGRect {
        let frame = CGRect(origin: .zero, size: frameSize)
        let clipped = boxRect.intersection(frame)
        return clipped.isNull ? boxRect : clipped
    }

    /// The painted content (ink + outline) in frame points.
    var contentRect: CGRect {
        CGRect(x: center.x - contentHalfWidth, y: center.y - contentHalfHeight, width: 2 * contentHalfWidth, height: 2 * contentHalfHeight)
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
        let boxHalfWidth: CGFloat, boxHalfHeight: CGFloat, contentHalfWidth: CGFloat, contentHalfHeight: CGFloat
        let minX: CGFloat, minY: CGFloat
        init(typesetScale: CGFloat, fontSize: CGFloat, strokeWidth: CGFloat, lines: [Line], boxHalfWidth: CGFloat,
             boxHalfHeight: CGFloat, contentHalfWidth: CGFloat, contentHalfHeight: CGFloat, minX: CGFloat, minY: CGFloat) {
            self.typesetScale = typesetScale; self.fontSize = fontSize; self.strokeWidth = strokeWidth; self.lines = lines
            self.boxHalfWidth = boxHalfWidth; self.boxHalfHeight = boxHalfHeight
            self.contentHalfWidth = contentHalfWidth; self.contentHalfHeight = contentHalfHeight
            self.minX = minX; self.minY = minY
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
        let key = faces == .approved ? "\(caption.text)\u{0}\(style.font.rawValue)|\(style.color.rawValue)|\(style.stroke?.rawValue ?? "-")|\(style.strokeWidth.rawValue)|\(style.size.level)|\(Double(frameSize.width))x\(Double(frameSize.height))" as NSString : nil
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
        contentHalfWidth = shape.contentHalfWidth
        contentHalfHeight = shape.contentHalfHeight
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
        let sizing = Self.sizing(text: text, style: style, height: height, faces: faces)
        var fontSize = sizing.fontSize
        var typeset = sizing.lines
        let strokeFactor = style.stroke == nil ? 0 : Self.strokeFactor(style.strokeWidth)
        // Never paint past the frame: a layout whose ink and outline would not fit (only possible between the presets
        // for long, wrapped text) shrinks uniformly, keeping its line breaks. The presets themselves always fit.
        var block = Self.measure(typeset, fontSize: fontSize, stroke: strokeFactor * fontSize)
        let overflow = max(2 * block.half / width, (block.bottom - block.top) / height)
        if overflow > 1 {
            fontSize /= overflow
            typeset = Self.retypeset(text, keeping: typeset, style: style, fontSize: fontSize, faces: faces)
            block = Self.measure(typeset, fontSize: fontSize, stroke: strokeFactor * fontSize)
            while max(2 * block.half / width, (block.bottom - block.top) / height) > 1 {
                fontSize *= 0.998
                typeset = Self.retypeset(text, keeping: typeset, style: style, fontSize: fontSize, faces: faces)
                block = Self.measure(typeset, fontSize: fontSize, stroke: strokeFactor * fontSize)
            }
        }
        let stroke = strokeFactor * fontSize
        let middle = (block.top + block.bottom) / 2
        let lines = block.rows.map { row in
            let drawX = row.ink.isNull || row.ink.isEmpty ? 0 : -row.ink.midX
            let baseline = row.y - middle
            var place = CGAffineTransform(translationX: drawX, y: baseline)
            return Line(line: row.line, baselineY: baseline, drawX: drawX, outline: row.outline.copy(using: &place) ?? row.outline,
                        textOffset: row.offset)
        }

        let half = block.half, contentHalfHeight = (block.bottom - block.top) / 2
        let boxHalfWidth = max(18 * unit, half + 7 * unit), boxHalfHeight = contentHalfHeight + 5 * unit
        let minX = min(0.5, (boxHalfWidth + 3 * unit) / width), minY = min(0.5, (boxHalfHeight + 7 * unit) / height)
        return Shape(typesetScale: scale, fontSize: fontSize * scale, strokeWidth: stroke * scale, lines: lines,
                     boxHalfWidth: boxHalfWidth * scale, boxHalfHeight: boxHalfHeight * scale,
                     contentHalfWidth: half * scale, contentHalfHeight: contentHalfHeight * scale, minX: minX, minY: minY)
    }

    // MARK: Sizing (ADR-056 Revision 4)

    /// One preset laid out by the original B-1 rule: the nominal size, wrapped at 0.88 of the frame width, shrunk in
    /// 0.4 u steps (not below 11 u) while the text block is taller than 0.31 of the frame. The level then only picks
    /// sizes between these results, so the three presets stay exactly as they were.
    private final class Presets {
        let sizes: [CGFloat]
        /// The `크게` lines: their breaks are kept from `크게` up to `최대`.
        let large: [(CTLine, Int)]
        init(sizes: [CGFloat], large: [(CTLine, Int)]) { self.sizes = sizes; self.large = large }
    }
    nonisolated(unsafe) private static let presetCache: NSCache<NSString, Presets> = {
        let cache = NSCache<NSString, Presets>()
        cache.countLimit = 64
        return cache
    }()
    private final class Fit { let size: CGFloat; let fillsHeight: Bool; init(size: CGFloat, fillsHeight: Bool) { self.size = size; self.fillsHeight = fillsHeight } }
    nonisolated(unsafe) private static let fitCache: NSCache<NSString, Fit> = {
        let cache = NSCache<NSString, Fit>()
        cache.countLimit = 64
        return cache
    }()

    private static func presets(text: String, style: ClipCaptionStyle, height: CGFloat, faces: ClipCaptionTypefaces) -> Presets {
        // The colour is part of the key: it is an attribute of the cached lines, which are drawn as they are.
        let key = faces == .approved ? "\(text)\u{0}\(style.font.rawValue)|\(style.color.rawValue)|\(Double(height))" as NSString : nil
        if let key, let hit = presetCache.object(forKey: key) { return hit }
        let width = Self.typesetWidth, unit = width / Self.referenceWidth
        var sizes: [CGFloat] = []
        var large: [(CTLine, Int)] = []
        for preset in ClipCaptionSize.Preset.allCases {
            var fontSize = 20.6 * Self.sizeFactor(preset) * width / 300
            var typeset = Self.typeset(text, style: style, fontSize: fontSize, wrapWidth: 0.88 * width, faces: faces)
            while CGFloat(typeset.count) * fontSize * 1.36 > height * 0.31, fontSize > 11 * unit {
                fontSize = max(11 * unit, fontSize - 0.4 * unit)
                typeset = Self.typeset(text, style: style, fontSize: fontSize, wrapWidth: 0.88 * width, faces: faces)
            }
            sizes.append(fontSize)
            if preset == .large { large = typeset }
        }
        let result = Presets(sizes: sizes, large: large)
        if let key { presetCache.setObject(result, forKey: key) }
        return result
    }

    /// `최대`: the `크게` lines at the largest size whose ink and whole outline still fit the frame — no margin, no
    /// selection box — and whether the height (not the width) is what stops it. Glyphs, outline and line pitch all
    /// scale with the font size, so one measured ratio gives the size; a final check keeps it inside.
    private static func maximumFit(text: String, style: ClipCaptionStyle, height: CGFloat, faces: ClipCaptionTypefaces) -> Fit {
        let strokeFactor = style.stroke == nil ? 0 : Self.strokeFactor(style.strokeWidth)
        let key = faces == .approved ? "\(text)\u{0}\(style.font.rawValue)|\(Double(strokeFactor))|\(Double(height))" as NSString : nil
        if let key, let hit = fitCache.object(forKey: key) { return hit }
        let width = Self.typesetWidth
        let presets = Self.presets(text: text, style: style, height: height, faces: faces)
        var fontSize = presets.sizes[2]
        var lines = presets.large
        func ratios() -> (CGFloat, CGFloat) {
            let block = Self.measure(lines, fontSize: fontSize, stroke: strokeFactor * fontSize)
            return (2 * block.half / width, (block.bottom - block.top) / height)
        }
        var (w, h) = ratios()
        for _ in 0..<3 where max(w, h) > 0 && abs(max(w, h) - 1) > 1e-4 {
            fontSize /= max(w, h)
            lines = Self.retypeset(text, keeping: lines, style: style, fontSize: fontSize, faces: faces)
            (w, h) = ratios()
        }
        while max(w, h) > 1 {
            fontSize *= 0.9995
            lines = Self.retypeset(text, keeping: lines, style: style, fontSize: fontSize, faces: faces)
            (w, h) = ratios()
        }
        let result = Fit(size: max(fontSize, presets.sizes[2]), fillsHeight: h > w)
        if let key { fitCache.setObject(result, forKey: key) }
        return result
    }

    /// The font size and lines of `style.size`: exactly a preset at its mark; between two presets the size moves
    /// linearly from one to the next (lines wrapped by the B-1 rule); from `크게` to `최대` it moves linearly to the
    /// maximum fit with the `크게` line breaks.
    private static func sizing(text: String, style: ClipCaptionStyle, height: CGFloat, faces: ClipCaptionTypefaces) -> (fontSize: CGFloat, lines: [(CTLine, Int)]) {
        let presets = Self.presets(text: text, style: style, height: height, faces: faces)
        let level = CGFloat(style.size.level)
        let marks = ClipCaptionSize.marks.map { CGFloat($0.level) }
        if level == marks[2] { return (presets.sizes[2], presets.large) }
        if level > marks[2] {
            let fit = Self.maximumFit(text: text, style: style, height: height, faces: faces)
            let t = (level - marks[2]) / (marks[3] - marks[2])
            let fontSize = presets.sizes[2] + (fit.size - presets.sizes[2]) * t
            return (fontSize, Self.retypeset(text, keeping: presets.large, style: style, fontSize: fontSize, faces: faces))
        }
        let index = level >= marks[1] ? 1 : 0
        let t = (level - marks[index]) / (marks[index + 1] - marks[index])
        let fontSize = presets.sizes[index] + (presets.sizes[index + 1] - presets.sizes[index]) * t
        return (fontSize, Self.typeset(text, style: style, fontSize: fontSize, wrapWidth: 0.88 * Self.typesetWidth, faces: faces))
    }

    /// What the size slider shows (`화면 너비 75%`): the share of the output frame's limiting dimension — the one that
    /// stops `최대` — the painted caption occupies. 100 only at `최대`; otherwise 1…99.
    struct Occupancy: Equatable {
        let fillsHeight: Bool
        let percent: Int
    }

    static func occupancy(of caption: ClipCaption, frameSize: CGSize = CGSize(width: 1080, height: 1920)) -> Occupancy {
        let layout = ClipCaptionLayout(caption: caption, frameSize: frameSize)
        let scale = max(frameSize.width, 1) / Self.typesetWidth
        let fit = Self.maximumFit(text: caption.text, style: caption.style, height: max(frameSize.height, 1) / scale, faces: .approved)
        let share = fit.fillsHeight ? 2 * layout.contentHalfHeight / max(frameSize.height, 1) : 2 * layout.contentHalfWidth / max(frameSize.width, 1)
        let percent = caption.style.size.isMaximum ? 100 : min(99, max(1, Int((share * 100).rounded())))
        return Occupancy(fillsHeight: fit.fillsHeight, percent: percent)
    }

    /// Ink rows of `typeset` at `fontSize` (prototype `placeText`): each line's ink centred horizontally, rows
    /// `1.36 × fontSize` apart; `half`, `top`, `bottom` bound the ink plus half the outline on every side.
    private struct Row { let line: CTLine; let ink: CGRect; let y: CGFloat; let outline: CGPath; let offset: Int }
    private static func measure(_ typeset: [(CTLine, Int)], fontSize: CGFloat, stroke: CGFloat) -> (rows: [Row], half: CGFloat, top: CGFloat, bottom: CGFloat) {
        let step = fontSize * 1.36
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
        return (rows, half, top, bottom)
    }

    /// The normalized centre that puts the box's `anchor` edge (or centre) on the frame's centreline, when allowed.
    static func target(half: CGFloat, span: CGFloat, low: CGFloat, anchor: ClipCaptionAnchor?) -> CGFloat? {
        guard let anchor else { return nil }
        let value = 0.5 - CGFloat(anchor.sign) * half / span
        return value >= low - 1e-7 && value <= 1 - low + 1e-7 ? value : nil
    }

    static func sizeFactor(_ size: ClipCaptionSize.Preset) -> CGFloat {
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

    /// The same line breaks as `lines` (each line's character range in its paragraph) typeset at `fontSize`.
    private static func retypeset(_ text: String, keeping lines: [(CTLine, Int)], style: ClipCaptionStyle, fontSize: CGFloat,
                                  faces: ClipCaptionTypefaces) -> [(CTLine, Int)] {
        let colour: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor(cgColor: color(style.color))]
        var typesetters: [Int: CTTypesetter] = [:]
        var strings: [Int: NSAttributedString] = [:]
        for (paragraph, offset) in paragraphs(text) {
            let string = ClipCaptionTypography.attributed(paragraph, font: style.font, size: fontSize, faces: faces, extra: colour)
            strings[offset] = string
            if string.length > 0 { typesetters[offset] = CTTypesetterCreateWithAttributedString(string) }
        }
        return lines.map { line, offset in
            guard let typesetter = typesetters[offset] else {
                return (CTLineCreateWithAttributedString(strings[offset] ?? NSAttributedString()), offset)
            }
            return (CTTypesetterCreateLine(typesetter, CTLineGetStringRange(line)), offset)
        }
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
