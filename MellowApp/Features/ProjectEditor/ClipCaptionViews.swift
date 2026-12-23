import CoreMedia
import CoreText
import SwiftUI
import UIKit

/// Phase 7 Simple Clip Text (owner-approved B-1, ADR-056). The `자막` tool of the Clip Edit Mode: the caption list
/// (`자막 n개`, `+ 자막 추가`, rows with a style sample, text, chevron and trash), the empty state with
/// `이전 클립 자막 복사`, and the nested caption editor (text field, `글꼴 / 글자색 / 윤곽선 / 크기 / 위치`). The caption
/// overlay draws the shared `ClipCaptionLayout` over the cropped 9:16 video. Presentation only: the model owns the
/// draft, nothing here saves.

enum CaptionPanelMetrics {
    /// The list content (header + two rows) and the nested editor's style area share heights so the preview above
    /// does not jump when the nested editor opens or closes.
    static let listHeight: CGFloat = 150
    static let categoryHeight: CGFloat = 56
    static let optionsHeight: CGFloat = 138
    static let rowHeight: CGFloat = 50
}

// MARK: - Overlay

/// The captions of one Clip drawn over the final 9:16 frame (the cropped video area). In the edit mode it also
/// hosts the interaction: tapping a caption opens it (list), and the caption being edited can be dragged with gentle
/// centreline snapping and mint guides. Box and guides are hidden while playing.
struct ClipCaptionOverlay: View {
    let captions: [ClipCaption]
    /// The caption of the open nested editor (box shown, draggable).
    var editingID: UUID? = nil
    /// Playback is running: captions only, no box, no guides, no touch targets.
    var isPlaying = false
    /// The list mode: a tap on a caption opens its nested editor.
    var openCaption: ((UUID) -> Void)? = nil
    /// A drag begins: playback stops first.
    var beginInteraction: () -> Void = {}
    var move: ((ClipCaptionPlacement) -> Void)? = nil

    @State private var drag: DragState?
    private struct DragState { var startCenter: CGPoint }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let layouts = captions.map { ClipCaptionLayout(caption: $0, frameSize: size) }
            let editing = layouts.first { $0.caption.id == editingID }
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    context.withCGContext { cg in
                        for layout in layouts { layout.draw(in: cg) }
                    }
                    if let editing, !isPlaying {
                        drawChrome(editing, others: layouts, in: &context, size: size)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                if !isPlaying {
                    if let editing, move != nil {
                        dragTarget(editing, size: size)
                    } else if let openCaption, editingID == nil {
                        ForEach(Array(layouts.enumerated()), id: \.element.caption.id) { index, layout in
                            let rect = Self.touchRect(layout.visibleBoxRect)
                            Button { openCaption(layout.caption.id) } label: {
                                Color.clear.contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                            .accessibilityIdentifier("previewCaption_\(index)")
                            .accessibilityLabel(L("자막 %@", layout.caption.text))
                            .accessibilityHint(L("자막을 편집해요."))
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("captionOverlay")
    }

    /// At least 44 pt around a caption box; the visible box itself never grows.
    static func touchRect(_ box: CGRect) -> CGRect {
        box.insetBy(dx: min(0, (box.width - 44) / 2), dy: min(0, (box.height - 44) / 2))
    }

    private func dragTarget(_ layout: ClipCaptionLayout, size: CGSize) -> some View {
        let rect = Self.touchRect(layout.visibleBoxRect)
        return Color.clear
            .contentShape(Rectangle())
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
            .gesture(
                DragGesture(minimumDistance: 1.5)
                    .onChanged { value in
                        if drag == nil {
                            beginInteraction()
                            drag = DragState(startCenter: layout.center)
                        }
                        guard let start = drag?.startCenter else { return }
                        let point = CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height)
                        move?(ClipCaptionAlignment.placement(dragging: layout, to: point, held: layout.caption.placement))
                    }
                    .onEnded { _ in drag = nil }
            )
            .accessibilityElement()
            .accessibilityIdentifier("editingCaption")
            .accessibilityLabel(L("자막 %@", layout.caption.text))
            .accessibilityValue(Self.describe(layout.caption.placement))
            .accessibilityHint(L("끌어서 옮기거나 동작으로 위치를 바꿔요."))
            .accessibilityAction(named: L("위로 옮기기")) { nudge(layout, dx: 0, dy: -0.02) }
            .accessibilityAction(named: L("아래로 옮기기")) { nudge(layout, dx: 0, dy: 0.02) }
            .accessibilityAction(named: L("왼쪽으로 옮기기")) { nudge(layout, dx: -0.02, dy: 0) }
            .accessibilityAction(named: L("오른쪽으로 옮기기")) { nudge(layout, dx: 0.02, dy: 0) }
    }

    private func nudge(_ layout: ClipCaptionLayout, dx: CGFloat, dy: CGFloat) {
        let point = CGPoint(x: layout.center.x + dx * layout.frameSize.width, y: layout.center.y + dy * layout.frameSize.height)
        move?(ClipCaptionAlignment.placement(dragging: layout, to: point, held: ClipCaptionPlacement(centerX: 0, centerY: 0)))
    }

    static func describe(_ placement: ClipCaptionPlacement) -> String {
        let x: String? = switch placement.alignX {
        case .start: L("왼쪽 끝")
        case .centre: L("좌우 가운데")
        case .end: L("오른쪽 끝")
        case nil: nil
        }
        let y: String? = switch placement.alignY {
        case .start: L("위쪽 끝")
        case .centre: L("상하 가운데")
        case .end: L("아래쪽 끝")
        case nil: nil
        }
        if placement.alignX == .centre, placement.alignY == .centre { return L("정중앙") }
        let parts = [x, y].compactMap { $0 }
        return parts.isEmpty ? L("자유 위치") : parts.joined(separator: " · ")
    }

    /// The edited caption's white box with corner brackets and, while dragging on a centreline contact, the mint
    /// guides (kept out of every caption box).
    private func drawChrome(_ layout: ClipCaptionLayout, others: [ClipCaptionLayout], in context: inout GraphicsContext, size: CGSize) {
        let box = layout.visibleBoxRect
        context.fill(Path(roundedRect: box, cornerRadius: 5), with: .color(.black.opacity(0.15)))
        context.stroke(Path(roundedRect: box, cornerRadius: 5), with: .color(.white.opacity(0.8)), lineWidth: 0.85)
        for (ix, iy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
            let x = ix == 0 ? box.minX : box.maxX, y = iy == 0 ? box.minY : box.maxY
            let dx: CGFloat = ix == 0 ? 1 : -1, dy: CGFloat = iy == 0 ? 1 : -1
            var bracket = Path()
            bracket.move(to: CGPoint(x: x + dx * 8, y: y))
            bracket.addLine(to: CGPoint(x: x + dx * 5, y: y))
            bracket.addQuadCurve(to: CGPoint(x: x, y: y + dy * 5), control: CGPoint(x: x, y: y))
            bracket.addLine(to: CGPoint(x: x, y: y + dy * 8))
            context.stroke(bracket, with: .color(.white), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
        }
        guard drag != nil else { return }
        let placement = layout.caption.placement
        let mint = EditorWorkspace.framingGuide
        func guide(vertical: Bool) {
            let mid = vertical ? size.width / 2 : size.height / 2
            let span = vertical ? size.height : size.width
            var holes: [(CGFloat, CGFloat)] = []
            for other in others {
                let rect = other.boxRect
                let crosses = vertical ? (rect.minX + 1 < mid && mid < rect.maxX - 1) : (rect.minY + 1 < mid && mid < rect.maxY - 1)
                if crosses { holes.append(vertical ? (rect.minY - 1.8, rect.maxY + 1.8) : (rect.minX - 1.8, rect.maxX + 1.8)) }
            }
            holes.sort { $0.0 < $1.0 }
            var begin: CGFloat = 0
            func segment(_ a: CGFloat, _ b: CGFloat) {
                guard b > a else { return }
                var path = Path()
                path.move(to: vertical ? CGPoint(x: mid, y: a) : CGPoint(x: a, y: mid))
                path.addLine(to: vertical ? CGPoint(x: mid, y: b) : CGPoint(x: b, y: mid))
                context.stroke(path, with: .color(.black.opacity(0.6)), lineWidth: 2.8)
                context.stroke(path, with: .color(mint), lineWidth: 1.45)
            }
            for hole in holes {
                segment(begin, hole.0)
                begin = max(begin, hole.1)
            }
            segment(begin, span)
            // An edge contact also marks the touching edge inside the box.
            let anchor = vertical ? placement.alignX : placement.alignY
            if anchor != .centre {
                var edge = Path()
                edge.move(to: vertical ? CGPoint(x: mid, y: layout.boxRect.minY + 2) : CGPoint(x: layout.boxRect.minX + 2, y: mid))
                edge.addLine(to: vertical ? CGPoint(x: mid, y: layout.boxRect.maxY - 2) : CGPoint(x: layout.boxRect.maxX - 2, y: mid))
                context.stroke(edge, with: .color(mint), lineWidth: 2.1)
            }
        }
        if placement.alignX != nil { guide(vertical: true) }
        if placement.alignY != nil { guide(vertical: false) }
    }
}

// MARK: - Playback row (자막 tool)

/// Play / pause of the selected range, its position slider and the Clip's (trimmed) duration.
struct CaptionPlaybackRow: View {
    let session: ClipEditSession
    let trimPreview: TrimPreviewController?

    var body: some View {
        HStack(spacing: 8) {
            CaptionPlayButton(session: session, trimPreview: trimPreview)
            if let selection = session.selection {
                GeometryReader { geometry in
                    let width = max(geometry.size.width - 16, 1)
                    let start = selection.start.seconds, length = max(selection.duration.seconds, 0.001)
                    let now = min(max(((trimPreview?.currentTime.seconds ?? start) - start) / length, 0), 1)
                    ZStack(alignment: .leading) {
                        Capsule().fill(EditorWorkspace.hairline).frame(height: 3).padding(.horizontal, 8)
                        Circle().fill(EditorWorkspace.primaryText).frame(width: 16, height: 16)
                            .offset(x: CGFloat(now) * width)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag in
                                guard let trimPreview else { return }
                                if !trimPreview.isScrubbing { trimPreview.beginScrub() }
                                let fraction = min(max((drag.location.x - 8) / width, 0), 1)
                                trimPreview.scrub(toSeconds: start + Double(fraction) * length)
                            }
                            .onEnded { _ in trimPreview?.endScrub() }
                    )
                    .accessibilityElement()
                    .accessibilityIdentifier("captionPlaybackPosition")
                    .accessibilityLabel(L("재생 위치"))
                    .accessibilityValue(ClipDurationText.string(seconds: max(0, (trimPreview?.currentTime.seconds ?? start) - start)))
                    .accessibilityAdjustableAction { direction in
                        guard let trimPreview else { return }
                        let step = length / 10 * (direction == .increment ? 1 : -1)
                        let target = min(max((trimPreview.currentTime.seconds) + step, start), start + length)
                        trimPreview.beginScrub()
                        trimPreview.scrub(toSeconds: target)
                        trimPreview.endScrub()
                    }
                }
                Text(ClipDurationText.string(selection.duration))
                    .font(.subheadline).monospacedDigit()
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .accessibilityIdentifier("captionClipDuration")
            } else {
                Spacer(minLength: 0)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(height: 44)
    }
}

struct CaptionPlayButton: View {
    let session: ClipEditSession
    let trimPreview: TrimPreviewController?

    var body: some View {
        let canPlay = !session.isClipUnavailable && session.selection != nil && trimPreview?.canTogglePlayback == true
        let playing = trimPreview?.isPlaying == true
        Button { trimPreview?.togglePlayback() } label: {
            Image(systemName: playing ? "pause.fill" : "play.fill")
                .font(.title3)
                .foregroundStyle(canPlay ? EditorWorkspace.primaryText : EditorWorkspace.hairline)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canPlay)
        .accessibilityIdentifier("captionPlayPause")
        .accessibilityLabel(playing ? L("일시정지") : L("선택 구간 재생"))
    }
}

// MARK: - List

/// `자막 n개` + `+ 자막 추가` and the ordered rows; or, with no caption, the large `+ 자막 추가` and (when the previous
/// Clip has captions) `이전 클립 자막 복사`.
struct CaptionListContent: View {
    let model: ProjectEditorModel
    let session: ClipEditSession
    let pausePlayback: () -> Void

    @State private var pendingDeletion: ClipCaption?
    @State private var copiedCount: Int?

    var body: some View {
        Group {
            if session.captions.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .frame(height: CaptionPanelMetrics.listHeight)
        .alert(L("자막 삭제"), isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
               presenting: pendingDeletion) { caption in
            Button(L("삭제"), role: .destructive) {
                model.deleteCaption(id: caption.id)
                pendingDeletion = nil
                AccessibilityNotification.Announcement(L("자막을 삭제했어요.")).post()
            }
            Button(L("취소"), role: .cancel) { pendingDeletion = nil }
        } message: { caption in
            Text(L("이 클립에서 “%@” 자막을 삭제할까요?", Self.excerpt(caption.text)))
        }
    }

    static func excerpt(_ text: String) -> String {
        let single = text.replacingOccurrences(of: "\n", with: " ")
        return single.count > 16 ? String(single.prefix(15)) + "…" : single
    }

    private var list: some View {
        VStack(spacing: 6) {
            HStack {
                Text(copiedCount.map { L("자막 %lld개를 복사했어요.", $0) } ?? L("자막 %lld개", session.captions.count))
                    .font(.headline)
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .lineLimit(1)
                    .accessibilityIdentifier("captionCount")
                Spacer(minLength: 8)
                Button {
                    pausePlayback()
                    model.beginNewCaption()
                } label: {
                    Label(L("자막 추가"), systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MellowDesignSystem.signatureOrange400)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .background(Color(red: 0.25, green: 0.16, blue: 0.12), in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .disabled(!model.canAdjustCaptions)
                .accessibilityIdentifier("addCaption")
            }
            .frame(height: 40)
            ScrollView(.vertical) {
                VStack(spacing: 6) {
                    ForEach(Array(session.captions.enumerated()), id: \.element.id) { index, caption in
                        row(caption, index: index)
                    }
                }
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.basedOnSize)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func row(_ caption: ClipCaption, index: Int) -> some View {
        HStack(spacing: 0) {
            Button {
                pausePlayback()
                model.beginEditingCaption(id: caption.id)
            } label: {
                HStack(spacing: 10) {
                    CaptionStyleSample(text: caption.text, style: caption.style)
                    Text(caption.text.replacingOccurrences(of: "\n", with: " "))
                        .font(.subheadline)
                        .foregroundStyle(EditorWorkspace.primaryText)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(EditorWorkspace.secondaryText)
                }
                .padding(.leading, 8)
                .padding(.trailing, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .accessibilityIdentifier("captionRow_\(index)")
            .accessibilityLabel(L("자막 %lld, %@", index + 1, caption.text))
            .accessibilityHint(L("자막을 편집해요."))
            Rectangle().fill(EditorWorkspace.hairline).frame(width: 1, height: 22).accessibilityHidden(true)
            Button {
                pausePlayback()
                pendingDeletion = caption
            } label: {
                Image(systemName: "trash")
                    .font(.body)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .accessibilityIdentifier("deleteCaption_\(index)")
            .accessibilityLabel(L("자막 삭제"))
            .accessibilityHint(L("“%@” 자막을 삭제해요. 확인을 물어요.", Self.excerpt(caption.text)))
        }
        .frame(height: CaptionPanelMetrics.rowHeight)
        .background(EditorWorkspace.control.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Button {
                pausePlayback()
                model.beginNewCaption()
            } label: {
                Label(L("자막 추가"), systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(MellowDesignSystem.signatureForeground)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(model.canAdjustCaptions ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.control,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .disabled(!model.canAdjustCaptions)
            .accessibilityIdentifier("addCaption")
            if model.canCopyPreviousCaptions {
                let count = model.previousClipCaptions.count
                Button {
                    pausePlayback()
                    let copied = model.copyPreviousCaptions()
                    guard copied > 0 else { return }
                    copiedCount = copied
                    AccessibilityNotification.Announcement(L("자막 %lld개를 복사했어요.", copied)).post()
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(2))
                        copiedCount = nil
                    }
                } label: {
                    Label(L("이전 클립 자막 복사"), systemImage: "doc.on.doc")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(EditorWorkspace.primaryText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(EditorWorkspace.control, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .accessibilityIdentifier("copyPreviousCaptions")
                .accessibilityHint(L("자막 %lld개의 스타일과 위치도 함께 복사해요.", count))
                Text(L("자막 %lld개의 스타일과 위치도 함께 복사해요.", count))
                    .font(.footnote)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .accessibilityHidden(true)
            } else {
                Text(L("이 클립이 재생되는 동안 자막이 보여요."))
                    .font(.footnote)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .accessibilityIdentifier("captionEmptyHint")
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
        .multilineTextAlignment(.center)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// The row badge (ADR-056 R1): `가`, `Aa`, `あ` or `12` from the caption's first supported letter, drawn in that
/// caption's face for the script and in its text colour on a dark tile. Decorative: the row label carries the text.
struct CaptionStyleSample: View {
    let text: String
    let style: ClipCaptionStyle

    var body: some View {
        let badge = ClipCaptionTypography.badge(for: text)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: badge.rawValue, attributes: [
            .font: ClipCaptionTypography.badgeFont(badge, font: style.font, size: 17),
            .foregroundColor: UIColor(cgColor: ClipCaptionLayout.color(style.color)),
        ]))
        // Centred on the glyph ink, not the line box: faces such as Dongle have a very tall line box.
        Canvas { context, size in
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            context.withCGContext { cg in
                cg.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                cg.textPosition = CGPoint(x: size.width / 2 - ink.midX, y: size.height / 2 + ink.midY)
                CTLineDraw(line, cg)
            }
        }
            .frame(width: 34, height: 34)
            .background(style.color == .black ? Color(white: 0.55) : Color(white: 0.06),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .dynamicTypeSize(.large)
            .accessibilityHidden(true)
    }
}

/// A short caption sample in the caption's own faces, centred on its glyph ink (not the line box) and scaled down
/// only when wider than the space: every face then sits at the same visual height.
struct CaptionInkSample: View {
    let text: String
    let font: ClipCaptionFont
    let size: CGFloat
    let color: UIColor

    /// The ink bounds (Core Text glyph-path bounds, baseline-relative, y up) at `size`; they scale linearly with size.
    private var ink: CGRect {
        let line = CTLineCreateWithAttributedString(ClipCaptionTypography.attributed(text, font: font, size: size))
        return CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    }

    var body: some View {
        GeometryReader { area in
            let ink = ink
            if ink.width > 0, ink.height > 0 {
                let fit = min(1, (area.size.width - 6) / ink.width, (area.size.height - 2) / ink.height)
                // A real `Text` (so the tile reads as text to accessibility and the contrast audit), placed by its
                // ink: its baseline sits `ink.midY` below the centre and its origin `ink.midX` left of it.
                ZStack {
                    Text(ClipCaptionTypography.swiftUIText(text, font: font, size: size * fit))
                        .foregroundStyle(Color(uiColor: color))
                        .lineLimit(1)
                        .fixedSize()
                        .alignmentGuide(VerticalAlignment.center) { $0[.firstTextBaseline] - ink.midY * fit }
                        .alignmentGuide(HorizontalAlignment.center) { $0[.leading] + ink.midX * fit }
                }
                .frame(width: area.size.width, height: area.size.height)
            }
        }
    }
}

// MARK: - Nested editor

/// The nested caption editor below the preview: play, the text field and the duration; the five style categories;
/// the selected category's options. While the keyboard is up the options fold away to keep the preview visible.
struct CaptionEditorPanel: View {
    let model: ProjectEditorModel
    let session: ClipEditSession
    let editor: CaptionEditorDraft
    let trimPreview: TrimPreviewController?
    @FocusState.Binding var textFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                CaptionPlayButton(session: session, trimPreview: trimPreview)
                HStack(spacing: 6) {
                    TextField(L("자막을 입력하세요"), text: Binding(get: { editor.text }, set: { model.updateCaptionText($0) }),
                              axis: .vertical)
                        .lineLimit(1...3)
                        .font(.body)
                        .foregroundStyle(EditorWorkspace.primaryText)
                        .focused($textFocused)
                        .submitLabel(.return)
                        .accessibilityIdentifier("captionTextField")
                        .accessibilityLabel(L("자막 글자"))
                    if !editor.text.isEmpty {
                        Button { model.updateCaptionText("") } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(EditorWorkspace.secondaryText)
                                .frame(width: 32, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("captionClearText")
                        .accessibilityLabel(L("글자 지우기"))
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .frame(minHeight: 44)
                .background(EditorWorkspace.control, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                if let selection = session.selection {
                    Text(ClipDurationText.string(selection.duration))
                        .font(.subheadline).monospacedDigit()
                        .foregroundStyle(EditorWorkspace.secondaryText)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            if editor.showsEmptyNotice {
                Text(L("자막을 입력해 주세요."))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MellowDesignSystem.signaturePeach300)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("captionEmptyNotice")
            }
            categoryRow
            if !textFocused {
                CaptionStyleOptions(model: model, editor: editor)
                    .frame(height: CaptionPanelMetrics.optionsHeight - (editor.showsEmptyNotice ? 26 : 0))
            }
        }
    }

    private var categoryRow: some View {
        HStack(spacing: 4) {
            ForEach(CaptionStyleCategory.allCases, id: \.self) { category in
                let selected = editor.category == category
                Button {
                    textFocused = false
                    trimPreview?.pause()
                    model.selectCaptionCategory(category)
                } label: {
                    VStack(spacing: 3) {
                        Self.icon(category)
                            .font(.system(size: 18, weight: .semibold))
                            .frame(height: 22)
                        Text(Self.title(category)).font(.caption2.weight(selected ? .semibold : .medium))
                    }
                    .foregroundStyle(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.primaryText)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(selected ? Color(red: 0.22, green: 0.14, blue: 0.11) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .accessibilityIdentifier("captionCategory_\(Self.key(category))")
                .accessibilityLabel(Self.title(category))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(height: CaptionPanelMetrics.categoryHeight)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    static func key(_ category: CaptionStyleCategory) -> String {
        switch category {
        case .font: "font"
        case .color: "color"
        case .stroke: "stroke"
        case .size: "size"
        case .position: "position"
        }
    }

    static func title(_ category: CaptionStyleCategory) -> String {
        switch category {
        case .font: L("글꼴")
        case .color: L("글자색")
        case .stroke: L("윤곽선")
        case .size: L("크기")
        case .position: L("위치")
        }
    }

    @ViewBuilder static func icon(_ category: CaptionStyleCategory) -> some View {
        switch category {
        case .font: Text(verbatim: "Aa")
        case .color: Image(systemName: "circle.inset.filled")
        case .stroke: Image(systemName: "a.circle")
        // Not the `textformat.size` symbol: it is localized (가가 in Korean); the B-1 glyph is a small and a large A.
        case .size: HStack(alignment: .lastTextBaseline, spacing: 0) {
            Text(verbatim: "A").font(.system(size: 11, weight: .semibold))
            Text(verbatim: "A").font(.system(size: 18, weight: .semibold))
        }
        case .position: Image(systemName: "rectangle.center.inset.filled")
        }
    }
}

/// The options of the selected style category.
struct CaptionStyleOptions: View {
    let model: ProjectEditorModel
    let editor: CaptionEditorDraft
    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize

    private var style: ClipCaptionStyle { editor.style }

    var body: some View {
        VStack(spacing: 10) {
            switch editor.category {
            case .font: fonts
            case .color: colors
            case .stroke: strokes
            case .size: sizes
            case .position: positions
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func set(_ change: (inout ClipCaptionStyle) -> Void) {
        var next = style
        change(&next)
        model.updateCaptionStyle(next)
    }

    private var sampleText: String {
        let trimmed = editor.text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: "")
        return trimmed.isEmpty ? "가" : String(trimmed.prefix(2))
    }

    /// ADR-063 A2: font tiles per row at accessibility sizes (five fonts → 3 + 2); ordinary sizes keep one row of five.
    static let accessibilityFontColumns = 3
    static let fontSampleHeight: CGFloat = 30
    static let fontLabelHeight: CGFloat = 16

    static func fontTitle(_ font: ClipCaptionFont) -> String {
        switch font {
        case .gothic: L("기본 고딕")
        case .rounded: L("둥근 고딕")
        case .serif: L("명조")
        case .handwriting: L("손글씨")
        case .boldGothic: L("굵은 고딕")
        }
    }

    static func colorTitle(_ color: ClipCaptionColor) -> String {
        switch color {
        case .white: L("흰색")
        case .black: L("검정")
        case .yellow: L("노랑")
        case .apricot: L("살구")
        case .pink: L("분홍")
        case .mint: L("민트")
        case .sky: L("하늘")
        case .lavender: L("보라")
        }
    }

    static func strokeTitle(_ color: ClipCaptionStrokeColor?) -> String {
        switch color {
        case nil: L("없음")
        case .black: L("검정")
        case .white: L("흰색")
        case .yellow: L("노랑")
        case .orange: L("주황")
        case .pink: L("분홍")
        case .mint: L("민트")
        case .sky: L("하늘")
        case .lavender: L("보라")
        }
    }

    private var fonts: some View {
        Group {
            if accessibilityTextSize {
                // ADR-063 A2: at accessibility sizes the five tiles sit 3 + 2, names may wrap and tiles grow; the fixed
                // options area scrolls when they need more height, so every font stays reachable and selectable.
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: Self.accessibilityFontColumns), spacing: 6) {
                        ForEach(ClipCaptionFont.allCases, id: \.self) { font in fontTile(font, flexible: true) }
                    }
                }
                .scrollIndicators(.visible)
                .scrollBounceBehavior(.basedOnSize)
                .accessibilityIdentifier("captionFontGrid")
            } else {
                HStack(spacing: 6) {
                    ForEach(ClipCaptionFont.allCases, id: \.self) { font in fontTile(font, flexible: false) }
                }
            }
        }
    }

    private func fontTile(_ font: ClipCaptionFont, flexible: Bool) -> some View {
        let selected = style.font == font
        return Button { set { $0.font = font } } label: {
            // A fixed sample area (glyphs centred on their ink, whatever the face's line box) above a fixed
            // label row, so the five labels share one baseline (Dongle's tall line box used to push its down).
            VStack(spacing: 4) {
                CaptionInkSample(text: sampleText, font: font, size: 20,
                                 color: UIColor(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.primaryText))
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.fontSampleHeight)
                if flexible {
                    Text(Self.fontTitle(font))
                        .font(.caption2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 2)
                        .padding(.bottom, 6)
                } else {
                    Text(Self.fontTitle(font))
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.secondaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.fontLabelHeight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: flexible ? nil : .infinity)
            .background(EditorWorkspace.control.opacity(selected ? 0.9 : 0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? MellowDesignSystem.signatureOrange400 : .clear, lineWidth: 1.6))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .accessibilityIdentifier("captionFont_\(font.rawValue)")
        .accessibilityLabel(Self.fontTitle(font))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var colors: some View {
        VStack(spacing: 4) {
            // The empty-text notice takes 26 pt from this area: the title row gives way so the slider keeps its room.
            if !editor.showsEmptyNotice {
                HStack {
                    Text(L("글자색")).font(.footnote).foregroundStyle(EditorWorkspace.secondaryText)
                    Spacer()
                    Text(Self.colorTitle(style.color)).font(.footnote.weight(.semibold)).foregroundStyle(EditorWorkspace.primaryText)
                }
            }
            HStack(spacing: 0) {
                ForEach(ClipCaptionColor.allCases, id: \.self) { color in
                    let selected = style.color == color
                    Button { set { $0.color = color } } label: {
                        Swatch(color: Color(cgColor: ClipCaptionLayout.color(color)), selected: selected, checkDark: color != .black)
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("captionColor_\(color.rawValue)")
                    .accessibilityLabel(Self.colorTitle(color))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)
            CaptionOpacityControl(model: model, opacity: style.opacity)
        }
    }

    private var strokes: some View {
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                let options: [ClipCaptionStrokeColor?] = [nil] + ClipCaptionStrokeColor.allCases.map { $0 }
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    let selected = style.stroke == option
                    Button { set { $0.stroke = option } } label: {
                        if let option {
                            Swatch(color: Color(cgColor: ClipCaptionLayout.color(option)), selected: selected, checkDark: option != .black)
                        } else {
                            Swatch(color: Color(white: 0.16), selected: selected, checkDark: false, crossed: true)
                        }
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("captionStroke_\(option?.rawValue ?? "none")")
                    .accessibilityLabel(L("윤곽선 %@", Self.strokeTitle(option)))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack(spacing: 6) {
                Text(L("두께")).font(.footnote).foregroundStyle(EditorWorkspace.secondaryText).frame(width: 40, alignment: .leading)
                ForEach(ClipCaptionStrokeWidth.allCases, id: \.self) { width in
                    let selected = style.strokeWidth == width
                    let title = switch width {
                    case .thin: L("얇게")
                    case .regular: L("보통")
                    case .thick: L("두껍게")
                    }
                    Button { set { $0.strokeWidth = width } } label: {
                        Text(title)
                            .font(.footnote.weight(selected ? .semibold : .regular))
                            .foregroundStyle(style.stroke == nil ? EditorWorkspace.disabledText
                                             : (selected ? MellowDesignSystem.signaturePeach100 : EditorWorkspace.primaryText))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(selected && style.stroke != nil ? Color(red: 0.29, green: 0.19, blue: 0.15) : EditorWorkspace.control.opacity(0.7),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .disabled(style.stroke == nil)
                    .accessibilityIdentifier("captionStrokeWidth_\(width.rawValue)")
                    .accessibilityLabel(L("두께 %@", title))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var sizes: some View {
        CaptionSizeControl(model: model, caption: editor.previewCaption, size: style.size)
    }

    private var positions: some View {
        VStack(spacing: 8) {
            Text(L("영상에서 자막을 끌어 원하는 곳에 놓으세요."))
                .font(.footnote)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    let quick = ClipCaptionPlacement.quick(index)
                    let selected = abs(editor.placement.centerX - 0.5) < 1e-6 && abs(editor.placement.centerY - quick.centerY) < 1e-6
                    let title = [L("위"), L("가운데"), L("아래")][index]
                    Button { model.updateCaptionPlacement(quick) } label: {
                        tile(selected: selected, title: title) {
                            ZStack(alignment: .top) {
                                RoundedRectangle(cornerRadius: 3).strokeBorder(lineWidth: 1.6).frame(width: 18, height: 26)
                                RoundedRectangle(cornerRadius: 1).frame(width: 11, height: 4).offset(y: 4 + CGFloat(index) * 7)
                            }
                        }
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("captionPosition_\(["top", "middle", "bottom"][index])")
                    .accessibilityLabel(L("%@로 정렬", title))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func tile<Content: View>(selected: Bool, title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 6) {
            content()
                .foregroundStyle(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.primaryText)
                .frame(height: 30)
            Text(title).font(.caption.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? MellowDesignSystem.signaturePeach100 : EditorWorkspace.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(selected ? Color(red: 0.23, green: 0.16, blue: 0.14) : EditorWorkspace.control.opacity(0.7),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(selected ? MellowDesignSystem.signatureOrange400 : .clear, lineWidth: 1.6))
        .contentShape(Rectangle())
    }
}

/// `글자 크기` (ADR-056 Revision 4): label, the limiting frame dimension and the caption's share of it in orange
/// (`화면 너비 75%`), a continuous slider (0…1000, orange active track, white thumb) and four tappable reference marks
/// `작게 / 보통 / 크게 / 최대` under it. Dragging updates the draft live and hides the selection box; nothing is saved
/// until the outer `완료`. The slider position is not the percentage: the percentage is what the caption occupies.
struct CaptionSizeControl: View {
    let model: ProjectEditorModel
    /// The caption as drawn (nil while its text is empty: no measurement).
    let caption: ClipCaption?
    let size: ClipCaptionSize

    /// UISlider's thumb is about 28 pt wide: values run from its centre at one end to its centre at the other.
    private static let thumbInset: CGFloat = 14

    private var occupancy: ClipCaptionLayout.Occupancy? {
        caption.map { ClipCaptionLayout.occupancy(of: $0) }
    }

    var body: some View {
        let occupancy = occupancy
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(L("글자 크기"))
                    .font(.footnote)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(Self.axisTitle(occupancy))
                    .font(.caption)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .lineLimit(1)
                    .accessibilityHidden(true)
                Text(verbatim: Self.percentText(occupancy))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(MellowDesignSystem.signatureOrange400)
                    .frame(minWidth: 40, alignment: .trailing)
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("captionSizeValue")
            }
            .frame(height: 22)
            Slider(
                value: Binding(get: { Double(size.level) }, set: { model.updateCaptionSize(Int($0.rounded())) }),
                in: Double(ClipCaptionSize.range.lowerBound)...Double(ClipCaptionSize.range.upperBound),
                step: 1,
                onEditingChanged: { model.setCaptionSizeAdjusting($0) }
            )
            .tint(MellowDesignSystem.signatureOrange400)
            .frame(height: 36)
            .accessibilityIdentifier("captionSizeSlider")
            .accessibilityLabel(L("글자 크기"))
            .accessibilityValue(Self.accessibilityValue(size: size, occupancy: occupancy))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.updateCaptionSize(Self.stepped(size.level, up: true))
                case .decrement: model.updateCaptionSize(Self.stepped(size.level, up: false))
                @unknown default: break
                }
            }
            GeometryReader { geometry in
                let track = max(geometry.size.width - 2 * Self.thumbInset, 1)
                ForEach(Array(ClipCaptionSize.marks.enumerated()), id: \.offset) { index, mark in
                    let selected = size == mark
                    let x = Self.thumbInset + track * CGFloat(mark.level) / CGFloat(ClipCaptionSize.range.upperBound)
                    Button { model.updateCaptionSize(mark.level) } label: {
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 1)
                                .fill(selected ? MellowDesignSystem.signatureOrange400 : Color(white: 0.44))
                                .frame(width: 2, height: 6)
                            Text(Self.markTitle(index))
                                .font(.caption.weight(selected ? .semibold : .regular))
                                .foregroundStyle(selected ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.secondaryText)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .frame(width: 54, height: 44, alignment: .top)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .position(x: x, y: 22)
                    .accessibilityIdentifier("captionSize_\(Self.markKey(index))")
                    .accessibilityLabel(L("크기 %@", Self.markTitle(index)))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .frame(height: 44)
        }
        .padding(.horizontal, 4)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    static func markTitle(_ index: Int) -> String {
        [L("작게"), L("보통"), L("크게"), L("최대")][index]
    }

    static func markKey(_ index: Int) -> String {
        ["small", "medium", "large", "maximum"][index]
    }

    static func axisTitle(_ occupancy: ClipCaptionLayout.Occupancy?) -> String {
        occupancy?.fillsHeight == true ? L("화면 높이") : L("화면 너비")
    }

    static func percentText(_ occupancy: ClipCaptionLayout.Occupancy?) -> String {
        occupancy.map { "\($0.percent)%" } ?? "–"
    }

    /// `보통, 화면 너비 32%`: the reference mark when the level is on one, then the occupancy.
    static func accessibilityValue(size: ClipCaptionSize, occupancy: ClipCaptionLayout.Occupancy?) -> String {
        let mark = ClipCaptionSize.marks.firstIndex(of: size).map(markTitle)
        let share = "\(axisTitle(occupancy)) \(percentText(occupancy))"
        return [mark, share].compactMap { $0 }.joined(separator: ", ")
    }

    /// The assistive adjustment: 50 levels (5 % of the slider) up or down, stopping on any reference mark passed on
    /// the way, clamped to the slider range.
    static func stepped(_ level: Int, up: Bool) -> Int {
        let range = ClipCaptionSize.range
        let next = min(max(level + (up ? 50 : -50), range.lowerBound), range.upperBound)
        let passed = ClipCaptionSize.marks.map(\.level).filter { up ? ($0 > level && $0 < next) : ($0 < level && $0 > next) }
        return (up ? passed.min() : passed.max()) ?? next
    }
}

/// One colour choice: a 30 pt swatch (44 pt target), a coral ring and a check when selected.
/// `불투명도` (ADR-056 Revision 2): label, a continuous 10–100 % slider in 1 % steps (orange active track) and the
/// value in orange tabular digits. Dragging updates the draft live and hides the caption's selection box so the
/// faded caption can be judged on its own; nothing is saved until the outer `완료`.
struct CaptionOpacityControl: View {
    let model: ProjectEditorModel
    let opacity: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(L("불투명도"))
                .font(.footnote)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .lineLimit(1)
                .fixedSize()
            Slider(
                value: Binding(get: { Double(opacity) }, set: { model.updateCaptionOpacity(ClipCaptionOpacity.clamped($0)) }),
                in: Double(ClipCaptionOpacity.minimum)...Double(ClipCaptionOpacity.full),
                step: 1,
                onEditingChanged: { model.setCaptionOpacityAdjusting($0) }
            )
            .tint(MellowDesignSystem.signatureOrange400)
            .accessibilityIdentifier("captionOpacitySlider")
            .accessibilityLabel(L("불투명도"))
            .accessibilityValue(Self.percent(opacity))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.updateCaptionOpacity(Self.stepped(opacity, up: true))
                case .decrement: model.updateCaptionOpacity(Self.stepped(opacity, up: false))
                @unknown default: break
                }
            }
            Text(verbatim: Self.percent(opacity))
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(MellowDesignSystem.signatureOrange400)
                .frame(width: 44, alignment: .trailing)
                .accessibilityHidden(true)
                .accessibilityIdentifier("captionOpacityValue")
        }
        .frame(minHeight: 36)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    static func percent(_ value: Int) -> String { "\(value)%" }

    /// The assistive adjustment: the next whole 10 % up or down (a value between tens lands on the nearest ten in that
    /// direction), clamped to 10–100 %. The slider itself still allows every 1 %.
    static func stepped(_ value: Int, up: Bool) -> Int {
        let next = up ? (value / 10 + 1) * 10 : ((value + 9) / 10 - 1) * 10
        return min(max(next, ClipCaptionOpacity.minimum), ClipCaptionOpacity.full)
    }
}

private struct Swatch: View {
    let color: Color
    let selected: Bool
    let checkDark: Bool
    var crossed = false

    var body: some View {
        ZStack {
            if selected { Circle().strokeBorder(MellowDesignSystem.signatureOrange400, lineWidth: 2).frame(width: 38, height: 38) }
            Circle().fill(color).frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(Color(white: 0.4), lineWidth: 1))
            if crossed {
                Rectangle().fill(MellowDesignSystem.signatureOrange400).frame(width: 2, height: 22).rotationEffect(.degrees(45))
            } else if selected {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(checkDark ? Color(white: 0.07) : .white)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }
}
