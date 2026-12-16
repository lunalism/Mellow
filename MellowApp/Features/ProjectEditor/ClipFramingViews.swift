import CoreMedia
import SwiftUI

/// Phase 7 Framing (owner-approved Option C-1, 2026-12-16). Shown over the preview canvas while the `구도 조절` tool
/// is active and the selected range is paused: the whole oriented source frame aspect-fits the canvas area, a white
/// 9:16 crop rectangle (the final output) sits on it with the outside dimmed, and the crop is moved by dragging
/// inside it, resized by any corner (opposite corner anchored, aspect kept) and zoomed by pinching anywhere. During a
/// manipulation a subtle rule-of-thirds grid and mint centre guides appear. No presets, sliders, numbers, aspect or
/// rotation controls. Presentation only: the model holds the draft, `ClipFramingGeometry` does the maths.
struct ClipFramingEditor: View {
    let model: ProjectEditorModel
    /// The paused source frame under the crop (nil while it loads).
    let image: CGImage?
    /// Playback of the selected range is running: only the transparent gesture surface remains (a touch pauses).
    let isPlaying: Bool
    let pausePlayback: () -> Void
    /// True while a finger is moving, resizing or pinching the crop.
    @Binding var isInteracting: Bool

    @State private var drag: DragAnchor?
    @State private var pinch: PinchAnchor?
    @State private var activeGestures: Set<Gesture> = []

    private enum Gesture: Hashable { case move, corner, pinch }
    private struct DragAnchor { var rect: CGRect; var translation: CGSize; var corner: ClipFramingGeometry.Corner? }
    private struct PinchAnchor { var rect: CGRect; var focus: CGPoint }

    /// Corner touch targets (invisible, larger than the visible 22 pt L-shaped handles).
    private static let cornerTarget: CGFloat = 44
    /// Move snap to exact centre, in points: small enough not to fight free positioning.
    private static let snapPoints: CGFloat = 4
    /// Centre guides show within this distance (points) when not snapping (resize / pinch).
    private static let guidePoints: CGFloat = 1

    var body: some View {
        GeometryReader { container in
            if let session = model.editSession, let geometry = session.framingGeometry, let crop = session.cropRect {
                let fit = Self.fitted(geometry.sourceSize, in: container.size)
                let pointsPerPixel = fit.width / geometry.sourceSize.width
                let cropView = CGRect(x: fit.minX + crop.minX * pointsPerPixel, y: fit.minY + crop.minY * pointsPerPixel,
                                      width: crop.width * pointsPerPixel, height: crop.height * pointsPerPixel)
                ZStack(alignment: .topLeading) {
                    if !isPlaying {
                        presentation(fit: fit, cropView: cropView, crop: crop, geometry: geometry, pointsPerPixel: pointsPerPixel)
                    }
                    // Move: drag inside the crop.
                    // It is also the crop's one accessibility element while paused (during playback the canvas shows the
                    // cropped output, so the element is withdrawn).
                    cropAccessibilityElement(
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: cropView.width, height: cropView.height),
                        geometry: geometry, crop: crop)
                        .accessibilityHidden(isPlaying)
                        .padding(.leading, cropView.minX).padding(.top, cropView.minY)
                        .gesture(dragGesture(corner: nil, geometry: geometry, pointsPerPixel: pointsPerPixel))
                    // Resize: the four corners (opposite corner anchored).
                    if !isPlaying {
                        ForEach(ClipFramingGeometry.Corner.allCases, id: \.self) { corner in
                            let point = Self.point(of: corner, in: cropView)
                            Color.clear
                                .contentShape(Rectangle())
                                .frame(width: Self.cornerTarget, height: Self.cornerTarget)
                                .padding(.leading, point.x - Self.cornerTarget / 2).padding(.top, point.y - Self.cornerTarget / 2)
                                .gesture(dragGesture(corner: corner, geometry: geometry, pointsPerPixel: pointsPerPixel))
                                .accessibilityIdentifier("framingCorner-\(corner)")
                                .accessibilityHidden(true)
                        }
                    }
                }
                .frame(width: container.size.width, height: container.size.height, alignment: .topLeading)
                .contentShape(Rectangle())
                // Pinch anywhere on the canvas; it runs alongside a move so one ↔ two fingers hand over smoothly.
                .simultaneousGesture(pinchGesture(fit: fit, geometry: geometry, pointsPerPixel: pointsPerPixel))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("framingEditor")
    }

    // MARK: Presentation

    @ViewBuilder
    private func presentation(fit: CGRect, cropView: CGRect, crop: CGRect, geometry: ClipFramingGeometry, pointsPerPixel: CGFloat) -> some View {
        if let image {
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: fit.width, height: fit.height)
                .padding(.leading, fit.minX).padding(.top, fit.minY)
                .accessibilityHidden(true)
        }
        // Outside the crop: dimmed (even-odd: the source minus the crop).
        Path { path in
            path.addRect(fit)
            path.addRect(cropView)
        }
        .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        if isInteracting {
            FramingThirdsGrid()
                .stroke(Color.white.opacity(0.35), lineWidth: 0.5)
                .frame(width: cropView.width, height: cropView.height)
                .padding(.leading, cropView.minX).padding(.top, cropView.minY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            let centring = FramingGuides.centring(crop: crop, geometry: geometry,
                                                  tolerancePixels: Self.guidePoints / max(pointsPerPixel, 0.0001))
            if centring.horizontal {
                Rectangle().fill(EditorWorkspace.framingGuide)
                    .frame(width: 1, height: cropView.height)
                    .padding(.leading, cropView.midX - 0.5).padding(.top, cropView.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if centring.vertical {
                Rectangle().fill(EditorWorkspace.framingGuide)
                    .frame(width: cropView.width, height: 1)
                    .padding(.leading, cropView.minX).padding(.top, cropView.midY - 0.5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        Rectangle()
            .strokeBorder(Color.white, lineWidth: 1.5)
            .frame(width: cropView.width, height: cropView.height)
            .padding(.leading, cropView.minX).padding(.top, cropView.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        FramingCornerHandles()
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .frame(width: cropView.width, height: cropView.height)
            .padding(.leading, cropView.minX).padding(.top, cropView.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// One VoiceOver element for the crop: increment / decrement zoom in / out around its centre, custom actions
    /// move it. Its frame is the crop rectangle on screen.
    private func cropAccessibilityElement(_ outline: some View, geometry: ClipFramingGeometry, crop: CGRect) -> some View {
        outline
            .accessibilityElement()
            .accessibilityIdentifier("framingCrop")
            .accessibilityLabel(L("화면에 담길 영역"))
            .accessibilityValue(geometry.isDefault(crop) ? L("기본 구도") : L("조절한 구도"))
            .accessibilityHint(L("위나 아래로 쓸어서 확대하거나 축소해요. 동작 메뉴로 위치를 옮겨요."))
            .accessibilityAdjustableAction { direction in
                let factor: CGFloat
                switch direction {
                case .increment: factor = 1.1
                case .decrement: factor = 1 / 1.1
                @unknown default: return
                }
                pausePlayback()
                model.setCropRect(geometry.zoomed(crop, by: factor, around: CGPoint(x: crop.midX, y: crop.midY)))
            }
            .accessibilityAction(named: L("왼쪽으로 옮기기")) { nudge(crop: crop, geometry: geometry, dx: -0.1, dy: 0) }
            .accessibilityAction(named: L("오른쪽으로 옮기기")) { nudge(crop: crop, geometry: geometry, dx: 0.1, dy: 0) }
            .accessibilityAction(named: L("위로 옮기기")) { nudge(crop: crop, geometry: geometry, dx: 0, dy: -0.1) }
            .accessibilityAction(named: L("아래로 옮기기")) { nudge(crop: crop, geometry: geometry, dx: 0, dy: 0.1) }
    }

    private func nudge(crop: CGRect, geometry: ClipFramingGeometry, dx: CGFloat, dy: CGFloat) {
        pausePlayback()
        model.setCropRect(geometry.moved(crop, by: CGSize(width: dx * crop.width, height: dy * crop.height)))
    }

    // MARK: Gestures

    private func dragGesture(corner: ClipFramingGeometry.Corner?, geometry: ClipFramingGeometry, pointsPerPixel: CGFloat) -> some SwiftUI.Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard model.canAdjustFraming, let current = model.editSession?.cropRect else { return }
                begin(corner == nil ? .move : .corner)
                // While two fingers pinch, the pinch owns the crop; the drag re-anchors once it ends (no jump).
                guard pinch == nil else { drag = nil; return }
                let anchor = drag ?? DragAnchor(rect: current, translation: value.translation, corner: corner)
                if drag == nil { drag = anchor }
                let delta = CGSize(width: (value.translation.width - anchor.translation.width) / pointsPerPixel,
                                   height: (value.translation.height - anchor.translation.height) / pointsPerPixel)
                if let corner = anchor.corner {
                    model.setCropRect(geometry.resized(anchor.rect, corner: corner, by: delta))
                } else {
                    let moved = geometry.moved(anchor.rect, by: delta)
                    model.setCropRect(geometry.snappedToCentre(moved, tolerance: Self.snapPoints / pointsPerPixel))
                }
            }
            .onEnded { _ in
                drag = nil
                end(corner == nil ? .move : .corner)
            }
    }

    private func pinchGesture(fit: CGRect, geometry: ClipFramingGeometry, pointsPerPixel: CGFloat) -> some SwiftUI.Gesture {
        MagnifyGesture(minimumScaleDelta: 0)
            .onChanged { value in
                guard model.canAdjustFraming, let current = model.editSession?.cropRect else { return }
                begin(.pinch)
                let anchor = pinch ?? PinchAnchor(
                    rect: current,
                    focus: CGPoint(x: (value.startLocation.x - fit.minX) / pointsPerPixel, y: (value.startLocation.y - fit.minY) / pointsPerPixel))
                if pinch == nil { pinch = anchor }
                drag = nil
                model.setCropRect(geometry.zoomed(anchor.rect, by: value.magnification, around: anchor.focus))
            }
            .onEnded { _ in
                pinch = nil
                drag = nil
                end(.pinch)
            }
    }

    private func begin(_ gesture: Gesture) {
        guard !activeGestures.contains(gesture) else { return }
        if activeGestures.isEmpty { pausePlayback() }
        activeGestures.insert(gesture)
        isInteracting = true
    }

    private func end(_ gesture: Gesture) {
        activeGestures.remove(gesture)
        if activeGestures.isEmpty { isInteracting = false }
    }

    // MARK: Geometry helpers

    /// `size` aspect-fitted and centred in `container`.
    static func fitted(_ size: CGSize, in container: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0, container.width > 0, container.height > 0 else { return .zero }
        let scale = min(container.width / size.width, container.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(x: (container.width - fitted.width) / 2, y: (container.height - fitted.height) / 2,
                      width: fitted.width, height: fitted.height)
    }

    static func point(of corner: ClipFramingGeometry.Corner, in rect: CGRect) -> CGPoint {
        switch corner {
        case .topLeading: return CGPoint(x: rect.minX, y: rect.minY)
        case .topTrailing: return CGPoint(x: rect.maxX, y: rect.minY)
        case .bottomLeading: return CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomTrailing: return CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }
}

/// Which centre guides a crop shows (vertical guide = horizontally centred, horizontal guide = vertically centred).
enum FramingGuides {
    static func centring(crop: CGRect, geometry: ClipFramingGeometry, tolerancePixels: CGFloat) -> (horizontal: Bool, vertical: Bool) {
        geometry.centring(of: crop, tolerance: max(tolerancePixels, 0.5))
    }
}

/// Rule-of-thirds lines inside the crop.
private struct FramingThirdsGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for fraction in [1.0 / 3.0, 2.0 / 3.0] {
            path.move(to: CGPoint(x: rect.minX + rect.width * fraction, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * fraction, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * fraction))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * fraction))
        }
        return path
    }
}

/// White L-shaped corner handles on the crop outline.
private struct FramingCornerHandles: Shape {
    func path(in rect: CGRect) -> Path {
        let length = min(22, rect.width / 3, rect.height / 3)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length)); path.addLine(to: CGPoint(x: rect.minX, y: rect.minY)); path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - length)); path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        return path
    }
}

/// The Framing tool's row in the edit panel (in place of the filmstrip): the one dedicated action, `초기화`.
struct FramingResetRow: View {
    let model: ProjectEditorModel
    let session: ClipEditSession
    let pausePlayback: () -> Void

    var body: some View {
        let canReset = session.canResetFraming && !model.isCommittingMutation
        Button {
            pausePlayback()
            model.resetFraming()
        } label: {
            Label(L("초기화"), systemImage: "arrow.counterclockwise")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(canReset ? EditorWorkspace.primaryText : EditorWorkspace.disabledText)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!canReset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityIdentifier("framingReset")
        .accessibilityLabel(L("구도 초기화"))
        .accessibilityHint(L("처음의 가운데 구도로 되돌려요. 완료를 눌러야 저장돼요."))
    }
}
