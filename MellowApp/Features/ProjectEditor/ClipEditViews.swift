import SwiftUI

/// Phase 7 Trim (B layout, owner-approved mockup 2026-12-15). The dock's trailing column offers `편집` for the
/// selected Clip (it takes the old trash slot); the edit mode replaces the transport row and the dock with the Trim
/// row, the filmstrip and the tool row (`길이 조절 | 삭제`), while the navigation bar carries `취소` / `클립 n / N` /
/// `완료`. Everything here only presents: the model owns the draft, the Trim preview owns playback.

/// Text buttons of the edit mode: pressed feedback only. Unlike `.plain`, the disabled state is NOT dimmed on top
/// of the explicit disabled colour (`EditorWorkspace.disabledText`), which already keeps text at ≥ 4.5:1; the
/// control is still `.disabled` for interaction and accessibility.
struct EditorTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// `편집` in the dock: orange glyph and caption, 44 pt target. Offered for any selected Clip (an unavailable one
/// opens the edit mode with only `삭제`); disabled while another edit, drag, import or lock is active.
struct EditClipButton: View {
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Image(systemName: "square.and.pencil").font(.system(size: 17, weight: .medium))
                Text(L("편집")).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(isEnabled ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.disabledText)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityIdentifier("editSelectedClip")
        .accessibilityLabel(L("편집"))
        .accessibilityHint(L("선택한 클립의 길이, 구도, 자막을 편집하거나 삭제해요."))
    }
}

/// The edit mode below the canvas: Trim row, filmstrip and tool row, in the dock's surface.
struct ClipEditPanel: View {
    let model: ProjectEditorModel
    let trimPreview: TrimPreviewController?
    let delete: () -> Void
    @FocusState.Binding var captionTextFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            if let session = model.editSession {
                if let editor = session.captionEditor {
                    CaptionEditorPanel(model: model, session: session, editor: editor, trimPreview: trimPreview,
                                       textFocused: $captionTextFocused)
                } else {
                    if session.tool == .captions {
                        CaptionPlaybackRow(session: session, trimPreview: trimPreview)
                        CaptionListContent(model: model, session: session, pausePlayback: { trimPreview?.pause() })
                    } else {
                        TrimInfoRow(model: model, session: session, trimPreview: trimPreview)
                        Group {
                            if session.tool == .framing {
                                FramingResetRow(model: model, session: session, pausePlayback: { trimPreview?.pause() })
                            } else {
                                TrimFilmstrip(model: model, session: session, trimPreview: trimPreview)
                            }
                        }
                        .frame(height: 64)
                    }
                    ClipEditToolRow(tool: session.tool, isTrimAvailable: session.canAdjust, isFramingAvailable: session.canAdjustFraming,
                                isCaptionsAvailable: session.canEditCaptions,
                                canDelete: model.canDeleteEditingClip, deleteHint: deleteHint(session),
                                select: { tool in
                                    trimPreview?.pause()
                                    model.selectEditTool(tool)
                                },
                                delete: delete)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(EditorWorkspace.dock, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("clipEditPanel")
    }

    private func deleteHint(_ session: ClipEditSession) -> String {
        if model.canDeleteEditingClip { return L("선택한 클립을 삭제해요. 실행 취소할 수 있어요.") }
        switch session.changedKinds {
        case [.framing]: return L("구도 조절을 완료하거나 취소한 뒤 삭제할 수 있어요.")
        case [.trim]: return L("길이 조절을 완료하거나 취소한 뒤 삭제할 수 있어요.")
        case [.captions]: return L("자막을 완료하거나 취소한 뒤 삭제할 수 있어요.")
        default: return L("편집을 완료하거나 취소한 뒤 삭제할 수 있어요.")
        }
    }
}

/// Play / pause of the selected range, `0.5초 → 3.2초` and the orange `선택 2.7초`.
private struct TrimInfoRow: View {
    let model: ProjectEditorModel
    let session: ClipEditSession
    let trimPreview: TrimPreviewController?

    var body: some View {
        HStack(spacing: 6) {
            let canPlay = session.canAdjust && trimPreview?.canTogglePlayback == true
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
            .accessibilityIdentifier("trimPlayPause")
            .accessibilityLabel(playing ? L("일시정지") : L("선택 구간 재생"))

            if let selection = session.selection {
                Text(L("%@ → %@", ClipDurationText.string(selection.start), ClipDurationText.string(selection.end)))
                    .font(.subheadline).monospacedDigit()
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .accessibilityIdentifier("trimRange")
                    .accessibilityLabel(L("시작 %@, 끝 %@", ClipDurationText.string(selection.start), ClipDurationText.string(selection.end)))
                Spacer(minLength: 8)
                Text(L("선택 %@", ClipDurationText.string(selection.duration)))
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(MellowDesignSystem.signatureOrange500)
                    .accessibilityIdentifier("trimSelectedDuration")
            } else {
                Spacer(minLength: 0)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(minHeight: 44)
    }
}

/// Frames across the accepted editable range, the selected range in a thick orange frame with chevron handles,
/// the outside dimmed, and a white playhead. Handles move on the Clip's frame grid (the model snaps); dragging
/// inside the selection scrubs. Disabled (no handles) for an unavailable Clip or an unknown grid.
private struct TrimFilmstrip: View {
    let model: ProjectEditorModel
    let session: ClipEditSession
    let trimPreview: TrimPreviewController?

    private static let handleWidth: CGFloat = 16
    private static let border: CGFloat = 3
    private let orange = MellowDesignSystem.signatureOrange500
    /// The handle value (seconds) when its drag began: the handle follows the finger's translation from there,
    /// so grabbing it never jumps it by the offset between the finger and the edge.
    @State private var dragOrigin: Double?

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width - 2 * Self.handleWidth, 1)
            let end = session.grid?.editableEnd.seconds ?? session.original?.end.seconds ?? 1
            let x: (Double) -> CGFloat = { Self.handleWidth + CGFloat($0 / max(end, 0.001)) * width }
            let seconds: (CGFloat) -> Double = { Double(($0 - Self.handleWidth) / width) * end }
            let secondsPerPoint = end / Double(width)
            ZStack(alignment: .topLeading) {
                frames
                    .frame(width: width, height: geometry.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .offset(x: Self.handleWidth)
                if session.canAdjust, let selection = session.selection {
                    let left = x(selection.start.seconds), right = x(selection.end.seconds)
                    // Outside the selection: dimmed.
                    Color.black.opacity(0.6).frame(width: max(0, left - Self.handleWidth), height: geometry.size.height)
                        .offset(x: Self.handleWidth)
                    Color.black.opacity(0.6).frame(width: max(0, Self.handleWidth + width - right), height: geometry.size.height)
                        .offset(x: right)
                    // Scrub surface inside the selection.
                    Color.clear.contentShape(Rectangle())
                        .frame(width: max(0, right - left), height: geometry.size.height)
                        .offset(x: left)
                        .gesture(scrubGesture(seconds: seconds))
                        .accessibilityHidden(true)
                    if let trimPreview {
                        Rectangle().fill(EditorWorkspace.primaryText)
                            .frame(width: 2, height: geometry.size.height + 6)
                            .offset(x: x(min(max(trimPreview.currentTime.seconds, selection.start.seconds), selection.end.seconds)) - 1, y: -3)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    // The orange frame and its two handles.
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(orange, lineWidth: Self.border)
                        .frame(width: right - left + 2 * Self.handleWidth, height: geometry.size.height)
                        .offset(x: left - Self.handleWidth)
                        .allowsHitTesting(false)
                    handle(edge: .start, selection: selection, height: geometry.size.height, secondsPerPoint: secondsPerPoint)
                        .offset(x: left - Self.handleWidth)
                    handle(edge: .end, selection: selection, height: geometry.size.height, secondsPerPoint: secondsPerPoint)
                        .offset(x: right)
                }
            }
            .coordinateSpace(.named("trimFilmstrip"))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trimFilmstrip")
    }

    @ViewBuilder private var frames: some View {
        HStack(spacing: 0) {
            if model.trimFilmstrip.isEmpty {
                EditorWorkspace.control
            } else {
                ForEach(Array(model.trimFilmstrip.enumerated()), id: \.offset) { _, image in
                    Image(decorative: image, scale: 1)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                }
            }
        }
        .opacity(session.canAdjust ? 1 : 0.35)
        .accessibilityHidden(true)
    }

    private func handle(edge: TrimPreviewController.Edge, selection: ClipTrimSelection, height: CGFloat, secondsPerPoint: Double) -> some View {
        let value = edge == .start ? selection.start : selection.end
        return ZStack {
            UnevenRoundedRectangle(topLeadingRadius: edge == .start ? 6 : 0, bottomLeadingRadius: edge == .start ? 6 : 0,
                                   bottomTrailingRadius: edge == .end ? 6 : 0, topTrailingRadius: edge == .end ? 6 : 0, style: .continuous)
                .fill(orange)
            Image(systemName: edge == .start ? "chevron.compact.left" : "chevron.compact.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(MellowDesignSystem.signatureForeground)
        }
        .frame(width: Self.handleWidth, height: height)
        // 44 pt touch target around the 16 pt handle.
        .frame(width: 44, height: max(height, 44))
        .contentShape(Rectangle())
        .offset(x: (Self.handleWidth - 44) / 2)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("trimFilmstrip"))
                .onChanged { drag in
                    let origin = dragOrigin ?? value.seconds
                    if dragOrigin == nil { dragOrigin = origin }
                    move(edge, toSeconds: origin + Double(drag.translation.width) * secondsPerPoint)
                }
                .onEnded { _ in dragOrigin = nil }
        )
        .accessibilityElement()
        .accessibilityIdentifier(edge == .start ? "trimStartHandle" : "trimEndHandle")
        .accessibilityLabel(edge == .start ? L("시작 지점") : L("끝 지점"))
        .accessibilityValue(ClipDurationText.string(value))
        .accessibilityHint(L("위나 아래로 쓸어서 조절해요."))
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1 : (direction == .decrement ? -1 : 0)
            guard step != 0 else { return }
            if edge == .start { model.adjustTrimStart(by: step) } else { model.adjustTrimEnd(by: step) }
            showDraft(edge)
        }
    }

    private func move(_ edge: TrimPreviewController.Edge, toSeconds value: Double) {
        if edge == .start { model.moveTrimStart(toSeconds: value) } else { model.moveTrimEnd(toSeconds: value) }
        showDraft(edge)
    }

    private func showDraft(_ edge: TrimPreviewController.Edge) {
        guard let selection = model.editSession?.selection else { return }
        trimPreview?.updateSelection(selection, showing: edge)
    }

    private func scrubGesture(seconds: @escaping (CGFloat) -> Double) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("trimFilmstrip"))
            .onChanged { drag in
                guard let trimPreview else { return }
                if !trimPreview.isScrubbing { trimPreview.beginScrub() }
                trimPreview.scrub(toSeconds: seconds(drag.location.x))
            }
            .onEnded { _ in trimPreview?.endScrub() }
    }
}

/// `✂ 길이 조절 | ⌗ 구도 조절 | T 자막 | 🗑 클립 삭제` (B-1, ADR-056; icon above its name). The selected tool is Mellow
/// orange; switching keeps every draft. `클립 삭제` deletes the Clip exactly like the old dock trash (no confirmation,
/// Undo restores it), and is disabled while any draft has changes (owner decisions 2026-12-15 / 2026-12-16).
private struct ClipEditToolRow: View {
    let tool: ClipEditTool
    let isTrimAvailable: Bool
    let isFramingAvailable: Bool
    let isCaptionsAvailable: Bool
    let canDelete: Bool
    let deleteHint: String
    let select: (ClipEditTool) -> Void
    let delete: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            toolButton(.trim, title: L("길이 조절"), isAvailable: isTrimAvailable, identifier: "trimTool") { Image(systemName: "scissors") }
            divider
            toolButton(.framing, title: L("구도 조절"), isAvailable: isFramingAvailable, identifier: "framingTool") { Image(systemName: "crop") }
            divider
            toolButton(.captions, title: L("자막"), isAvailable: isCaptionsAvailable, identifier: "captionsTool") {
                Text("T").font(.system(size: 20, weight: .bold))
            }
            divider
            Button(action: delete) {
                item(title: L("클립 삭제"), color: canDelete ? EditorWorkspace.primaryText : EditorWorkspace.disabledText, selected: false) {
                    Image(systemName: "trash")
                }
            }
            .buttonStyle(EditorTextButtonStyle())
            .disabled(!canDelete)
            .accessibilityIdentifier("deleteSelectedClip")
            .accessibilityLabel(L("클립 삭제"))
            .accessibilityHint(deleteHint)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var divider: some View {
        Rectangle().fill(EditorWorkspace.hairline).frame(width: 1, height: 26).accessibilityHidden(true)
    }

    private func item<Icon: View>(title: String, color: Color, selected: Bool, @ViewBuilder icon: () -> Icon) -> some View {
        VStack(spacing: 3) {
            icon().font(.system(size: 18, weight: .medium)).frame(height: 22)
            Text(title).font(.caption.weight(selected ? .semibold : .medium)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, minHeight: 48)
        .contentShape(Rectangle())
    }

    private func toolButton<Icon: View>(_ value: ClipEditTool, title: String, isAvailable: Bool, identifier: String,
                                        @ViewBuilder icon: () -> Icon) -> some View {
        let selected = tool == value
        let color = !isAvailable ? EditorWorkspace.disabledText : (selected ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.primaryText)
        return Button { select(value) } label: {
            item(title: title, color: color, selected: selected, icon: icon)
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isAvailable)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected && isAvailable ? .isSelected : [])
    }
}
