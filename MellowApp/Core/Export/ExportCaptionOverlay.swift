import CoreGraphics
import CoreVideo
import Foundation

/// ADR-060 C1 caption burn-in: one Clip's captions drawn ONCE with the same `ClipCaptionLayout.draw(in:)` the preview
/// uses, into a transparent image covering only their compositing bounds (frame pixels, top-left origin, y down), and
/// then composited source-over onto every frame of that Clip.
struct ExportCaptionOverlay: @unchecked Sendable {
    // Immutable `CGImage`, only read while compositing — the reason the value may cross to the render queue.
    let image: CGImage
    /// Where the image sits in the frame (top-left origin).
    let rect: CGRect

    static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    /// Nil when there is nothing visible to draw.
    static func make(captions: [ClipCaption], frameSize: CGSize = ExportProfile.renderSize) -> ExportCaptionOverlay? {
        guard !captions.isEmpty else { return nil }
        let layouts = captions.map { ClipCaptionLayout(caption: $0, frameSize: frameSize) }
        let union = layouts.map(\.compositingBounds).reduce(CGRect.null) { $0.union($1) }
        let rect = union.intersection(CGRect(origin: .zero, size: frameSize)).integral
        guard !rect.isNull, rect.width > 0, rect.height > 0,
              let context = CGContext(data: nil, width: Int(rect.width), height: Int(rect.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: colorSpace, bitmapInfo: bitmapInfo) else { return nil }
        // Draw in frame coordinates (y down), offset to the image's origin.
        context.translateBy(x: 0, y: rect.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        for layout in layouts { layout.draw(in: context) }
        guard let image = context.makeImage() else { return nil }
        return ExportCaptionOverlay(image: image, rect: rect)
    }

    /// Overlays per Clip identity (Clips without captions have none).
    static func make(for captions: [UUID: [ClipCaption]]) -> [UUID: ExportCaptionOverlay] {
        captions.compactMapValues { make(captions: $0) }
    }

    /// Source-over composite onto a BGRA frame in place. Returns false when the buffer cannot be drawn into.
    @discardableResult
    func composite(onto pixels: CVPixelBuffer) -> Bool {
        guard CVPixelBufferGetPixelFormatType(pixels) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(pixels, []) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(pixels, []) }
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(pixels), width: CVPixelBufferGetWidth(pixels),
                                      height: CVPixelBufferGetHeight(pixels), bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(pixels), space: Self.colorSpace,
                                      bitmapInfo: Self.bitmapInfo) else { return false }
        let height = CGFloat(CVPixelBufferGetHeight(pixels))
        context.draw(image, in: CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height))
        return true
    }
}
