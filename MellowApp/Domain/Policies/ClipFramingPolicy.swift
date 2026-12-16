import CoreGraphics
import Foundation

/// Phase 7 Framing (owner-approved Option C-1, 2026-12-16): the crop of one Clip's oriented presentation frame that
/// becomes the Project output, as a rectangle in presentation pixels (origin top-left, y down).
///
/// The persisted value stays `ClipFraming` (ADR-022 metadata framing, resolution-independent): the crop centre as a
/// fraction of the presentation frame and the magnification relative to the centred Fill + Crop. `nil` is the
/// default centred Fill + Crop. This type converts between the two and implements every direct manipulation —
/// move, corner resize, pinch — so the result is always a crop of the output aspect that lies entirely inside the
/// source: no empty or black output area is possible. It mirrors `PreviewCanvasGeometry.transform` exactly.
struct ClipFramingGeometry: Equatable, Sendable {
    enum Corner: CaseIterable, Sendable { case topLeading, topTrailing, bottomLeading, bottomTrailing }

    /// The oriented (preferred-transform) presentation size of the Clip's working media, in pixels.
    let sourceSize: CGSize
    /// Output width / height (9:16 for a Portrait Project).
    let outputAspect: CGFloat

    /// Technical minimum crop width in source pixels. Working media is at most 1080 px wide (ADR-047) and the output
    /// canvas is 1080 px wide, so a 180 px crop is already a 6× upscale in the composition — beyond that the frame is
    /// visibly blocky — and on an iPhone 12 it keeps the crop rectangle large enough to hold four corner handles.
    /// Not a preset: magnification is continuous up to this bound.
    static let minimumCropWidth: CGFloat = 180

    init?(sourceSize: CGSize, outputAspect: CGFloat) {
        guard sourceSize.width.isFinite, sourceSize.height.isFinite, sourceSize.width > 0, sourceSize.height > 0,
              outputAspect.isFinite, outputAspect > 0 else { return nil }
        self.sourceSize = sourceSize
        self.outputAspect = outputAspect
    }

    init?(sourceSize: CGSize, orientation: ProjectOrientation) {
        self.init(sourceSize: sourceSize, outputAspect: orientation.outputAspect)
    }

    /// The default centred Fill + Crop size: the largest output-aspect rectangle that fits the source.
    var fillSize: CGSize {
        let width = min(sourceSize.width, sourceSize.height * outputAspect)
        return CGSize(width: width, height: width / outputAspect)
    }

    /// The smallest crop width allowed (never larger than the fill width, so a tiny source still works).
    var minimumWidth: CGFloat { min(Self.minimumCropWidth, fillSize.width) }

    /// The largest magnification relative to Fill + Crop.
    var maximumScale: Double { Double(fillSize.width / minimumWidth) }

    var bounds: CGRect { CGRect(origin: .zero, size: sourceSize) }

    var defaultRect: CGRect { rect(for: nil) }

    // MARK: ClipFraming <-> rectangle

    /// The crop for a stored framing — the same clamping `PreviewCanvasGeometry.transform` applies.
    func rect(for framing: ClipFraming?) -> CGRect {
        let scale = framing.map { $0.scale.isFinite ? min(max(1, $0.scale), maximumScale) : 1 } ?? 1
        let size = CGSize(width: fillSize.width / scale, height: fillSize.height / scale)
        let centerX = framing.map { Self.unit($0.normalizedCenterX) } ?? 0.5
        let centerY = framing.map { Self.unit($0.normalizedCenterY) } ?? 0.5
        let origin = CGPoint(x: centerX * sourceSize.width - size.width / 2, y: centerY * sourceSize.height - size.height / 2)
        return clampedPosition(CGRect(origin: origin, size: size))
    }

    /// The framing that reproduces `rect` (after clamping); nil when it is the default centred Fill + Crop.
    func framing(for rect: CGRect) -> ClipFraming? {
        let crop = clamped(rect)
        guard !isDefault(crop) else { return nil }
        return ClipFraming(normalizedCenterX: Double(crop.midX / sourceSize.width),
                           normalizedCenterY: Double(crop.midY / sourceSize.height),
                           scale: Double(fillSize.width / crop.width))
    }

    /// True when `rect` is the default crop (within a hundredth of a pixel).
    func isDefault(_ rect: CGRect) -> Bool { Self.same(rect, defaultRect) }

    /// True when two framings describe the same crop of this source (nil and an explicit default are equal).
    func isSame(_ a: ClipFraming?, _ b: ClipFraming?) -> Bool { Self.same(rect(for: a), rect(for: b)) }

    // MARK: Manipulation

    /// The crop dragged by `translation` (source pixels) from where the gesture began.
    func moved(_ start: CGRect, by translation: CGSize) -> CGRect {
        clampedPosition(start.offsetBy(dx: translation.width, dy: translation.height))
    }

    /// The crop resized by dragging `corner` by `translation` (source pixels) from where the gesture began. The
    /// opposite corner stays anchored, the output aspect is kept, the rectangle never inverts (it stops at the
    /// minimum size instead) and never leaves the source.
    func resized(_ start: CGRect, corner: Corner, by translation: CGSize) -> CGRect {
        let crop = clamped(start)
        let right = corner == .topTrailing || corner == .bottomTrailing
        let down = corner == .bottomLeading || corner == .bottomTrailing
        let anchor = CGPoint(x: right ? crop.minX : crop.maxX, y: down ? crop.minY : crop.maxY)
        let moving = CGPoint(x: (right ? crop.maxX : crop.minX) + translation.width,
                             y: (down ? crop.maxY : crop.minY) + translation.height)
        // Signed extents toward the dragged corner: crossing the anchor gives a negative extent, i.e. the minimum.
        let extentX = (moving.x - anchor.x) * (right ? 1 : -1)
        let extentY = (moving.y - anchor.y) * (down ? 1 : -1)
        let available = min(right ? sourceSize.width - anchor.x : anchor.x,
                            (down ? sourceSize.height - anchor.y : anchor.y) * outputAspect,
                            fillSize.width)
        // The finger projected onto the crop's diagonal: horizontal, vertical and diagonal drags all resize smoothly,
        // and the corner stays under the finger along the diagonal.
        let diagonal = CGSize(width: outputAspect, height: 1)
        let along = (extentX * diagonal.width + extentY * diagonal.height)
            / (diagonal.width * diagonal.width + diagonal.height * diagonal.height)
        let width = min(max(along * outputAspect, minimumWidth), max(available, minimumWidth))
        let height = width / outputAspect
        let origin = CGPoint(x: right ? anchor.x : anchor.x - width, y: down ? anchor.y : anchor.y - height)
        return clamped(CGRect(origin: origin, size: CGSize(width: width, height: height)))
    }

    /// The crop magnified by `magnification` (> 1 zooms in: the crop shrinks) around `focus` (source pixels; kept
    /// at the same place in the output where possible), from where the pinch began.
    func zoomed(_ start: CGRect, by magnification: CGFloat, around focus: CGPoint) -> CGRect {
        let crop = clamped(start)
        guard magnification.isFinite, magnification > 0 else { return crop }
        let width = min(max(crop.width / magnification, minimumWidth), fillSize.width)
        let ratio = width / crop.width
        let anchor = CGPoint(x: min(max(focus.x, crop.minX), crop.maxX), y: min(max(focus.y, crop.minY), crop.maxY))
        let origin = CGPoint(x: anchor.x - (anchor.x - crop.minX) * ratio, y: anchor.y - (anchor.y - crop.minY) * ratio)
        return clampedPosition(CGRect(origin: origin, size: CGSize(width: width, height: width / outputAspect)))
    }

    /// Size within `minimumWidth ... fillWidth` (aspect kept, around the centre), then position inside the source.
    func clamped(_ rect: CGRect) -> CGRect {
        guard rect.width.isFinite, rect.height.isFinite, rect.minX.isFinite, rect.minY.isFinite, rect.width > 0 else {
            return defaultRect
        }
        let width = min(max(rect.width, minimumWidth), fillSize.width)
        let size = CGSize(width: width, height: width / outputAspect)
        return clampedPosition(CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                                      width: size.width, height: size.height))
    }

    // MARK: Alignment guides

    /// Which centre guides apply: the crop is horizontally (vertical guide) and / or vertically (horizontal guide)
    /// centred on the source, within `tolerance` source pixels.
    func centring(of rect: CGRect, tolerance: CGFloat) -> (horizontal: Bool, vertical: Bool) {
        (abs(rect.midX - sourceSize.width / 2) <= tolerance, abs(rect.midY - sourceSize.height / 2) <= tolerance)
    }

    /// A gentle magnet for moves only: an axis within `tolerance` of centre lands exactly on it, so the guide means
    /// exactly centred; further away the crop follows the finger freely.
    func snappedToCentre(_ rect: CGRect, tolerance: CGFloat) -> CGRect {
        let centring = centring(of: rect, tolerance: tolerance)
        var result = rect
        if centring.horizontal { result.origin.x = sourceSize.width / 2 - rect.width / 2 }
        if centring.vertical { result.origin.y = sourceSize.height / 2 - rect.height / 2 }
        return clampedPosition(result)
    }

    // MARK: Internals

    private func clampedPosition(_ rect: CGRect) -> CGRect {
        let x = min(max(rect.minX, 0), max(0, sourceSize.width - rect.width))
        let y = min(max(rect.minY, 0), max(0, sourceSize.height - rect.height))
        return CGRect(x: x, y: y, width: rect.width, height: rect.height)
    }

    private static func unit(_ value: Double) -> CGFloat { value.isFinite ? CGFloat(min(1, max(0, value))) : 0.5 }

    private static func same(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.01 && abs(a.minY - b.minY) < 0.01 && abs(a.width - b.width) < 0.01 && abs(a.height - b.height) < 0.01
    }
}

extension ProjectOrientation {
    /// Output width / height of the Project canvas (ADR-013 / ADR-022).
    var outputAspect: CGFloat {
        switch self {
        case .portrait9x16: return 9.0 / 16.0
        case .landscape16x9: return 16.0 / 9.0
        }
    }
}
