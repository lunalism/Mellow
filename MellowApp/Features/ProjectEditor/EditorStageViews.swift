import SwiftUI
import UIKit

/// ADR-059 navigation-bar title of a workflow stage: the stage name, and below it the selected Clip's position
/// (`클립 6 / 9`) on `영상 편집` and `소리 편집`.
struct EditorStageTitle: View {
    let title: String
    let identifier: String
    /// One-based position and count; nil on `최종 확인`.
    var position: (index: Int, count: Int)?

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .foregroundStyle(EditorWorkspace.primaryText)
                .lineLimit(1)
                .accessibilityIdentifier(identifier)
                .accessibilityAddTraits(.isHeader)
            if let position {
                Text(L("클립 %lld / %lld", position.index, position.count))
                    .font(.caption2).monospacedDigit()
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .lineLimit(1)
                    .accessibilityIdentifier("selectedClipPosition")
                    .accessibilityLabel(position.count == 0 ? L("클립 없음") : L("%lld개 중 %lld번째", position.count, position.index))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The orange forward action of a stage (`다음`), and the same shape for `완료` / `적용`-like confirmations.
struct EditorStagePrimaryButton: View {
    let title: String
    let identifier: String
    let isEnabled: Bool
    var hint: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(isEnabled ? MellowDesignSystem.signatureForeground : EditorWorkspace.disabledText)
                .padding(.horizontal, 14)
                .frame(minHeight: 32)
                .background(isEnabled ? MellowDesignSystem.signatureOrange500 : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(isEnabled ? Color.clear : EditorWorkspace.hairline, lineWidth: 1))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

/// `이전` (chevron + text): back to the previous stage, keeping every change made there.
struct EditorStageBackButton: View {
    let isEnabled: Bool
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left").font(.body.weight(.semibold))
                Text(L("이전")).font(.body).lineLimit(1).fixedSize()
            }
            .foregroundStyle(isEnabled ? EditorWorkspace.primaryText : EditorWorkspace.disabledText)
            .padding(.horizontal, 4)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier("stagePrevious")
        .accessibilityLabel(L("이전"))
        .accessibilityHint(hint)
    }
}

/// The `순서` tool (ADR-059): the draft order as numbered thumbnails (the moving Clip highlighted), tap a slot to move
/// it there, or `앞으로` / `뒤로` one position at a time. `완료` in the navigation bar commits ONE reorder.
struct ClipOrderPanel: View {
    let model: ProjectEditorModel
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let clips = model.orderDraftClips
        let destination = model.orderDraft?.destination ?? 0
        VStack(spacing: 12) {
            Text(L("%lld / %lld번째 위치", destination + 1, clips.count))
                .font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(EditorWorkspace.primaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .accessibilityIdentifier("orderPosition")
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(clips.enumerated()), id: \.element.id) { index, clip in
                            cell(clip: clip, index: index, count: clips.count, moving: index == destination)
                                .id(clip.id)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                }
                .frame(height: 92)
                .onChange(of: destination, initial: true) { _, _ in
                    guard let id = model.orderDraft?.clipID else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
            HStack(spacing: 10) {
                moveButton(L("앞으로"), symbol: "chevron.left", identifier: "orderEarlier", enabled: destination > 0) {
                    model.moveOrderDraft(by: -1)
                }
                moveButton(L("뒤로"), symbol: "chevron.right", identifier: "orderLater", enabled: destination < clips.count - 1) {
                    model.moveOrderDraft(by: 1)
                }
            }
        }
        .padding(12)
        .background(EditorWorkspace.dock, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("orderPanel")
    }

    private func cell(clip: VlogClip, index: Int, count: Int, moving: Bool) -> some View {
        Button { model.setOrderDestination(index) } label: {
            ZStack(alignment: .bottom) {
                thumbnail(clip.id)
                    .frame(width: 48, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text("\(index + 1)")
                    .font(.caption.weight(.bold)).monospacedDigit()
                    .foregroundStyle(moving ? MellowDesignSystem.signatureForeground : EditorWorkspace.primaryText)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(moving ? MellowDesignSystem.signatureOrange500 : Color.black,
                                in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .padding(.bottom, 4)
            }
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(moving ? MellowDesignSystem.signatureOrange500 : Color.white.opacity(0.13), lineWidth: moving ? 2.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("orderSlot-\(index + 1)")
        .accessibilityLabel(moving ? L("%lld번째 위치, 옮길 클립", index + 1) : L("%lld번째 위치", index + 1))
        .accessibilityAddTraits(moving ? .isSelected : [])
    }

    @ViewBuilder
    private func thumbnail(_ clipID: UUID) -> some View {
        if case .ready(let image) = model.thumbnail(for: clipID) {
            Image(uiImage: UIImage(cgImage: image, scale: displayScale, orientation: .up))
                .resizable()
                .scaledToFill()
        } else {
            Color(white: 0.2)
        }
    }

    private func moveButton(_ title: String, symbol: String, identifier: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.footnote.weight(.semibold))
                Text(title).font(.body)
            }
            // Disabled reads as an outline without fill; the text stays above 4.5:1 on the panel.
            .foregroundStyle(enabled ? EditorWorkspace.primaryText : EditorWorkspace.secondaryText)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(enabled ? EditorWorkspace.control : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(EditorWorkspace.hairline, lineWidth: enabled ? 0 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!enabled)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }
}

/// `최종 확인` bottom actions (ADR-059): `영상 저장` and `공유` are Phase 9 work. Until then they are shown disabled with
/// an honest note; nothing is encoded, saved or shared.
struct FinalReviewActions: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                action(L("영상 저장"), symbol: "square.and.arrow.down", identifier: "reviewSaveVideo")
                action(L("공유"), symbol: "square.and.arrow.up", identifier: "reviewShare")
                    .frame(maxWidth: 120)
            }
            Text(L("영상 저장과 공유는 아직 준비 중이에요."))
                .font(.footnote)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("reviewExportNotice")
        }
        .padding(.horizontal, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func action(_ title: String, symbol: String, identifier: String) -> some View {
        Button {} label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.body.weight(.semibold))
                Text(title).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            // Readable although unavailable: the disabled trait and the notice say it is not ready yet.
            .foregroundStyle(EditorWorkspace.secondaryText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(EditorWorkspace.dock, in: Capsule())
            .overlay(Capsule().strokeBorder(EditorWorkspace.hairline, lineWidth: 1))
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(true)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityHint(L("영상 저장과 공유는 아직 준비 중이에요."))
    }
}

/// `크게 보기` / `원래 크기로` of `최종 확인`.
struct ReviewExpandButton: View {
    let isExpanded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.body.weight(.semibold))
                .foregroundStyle(EditorWorkspace.primaryText)
                .frame(width: 44, height: 44)
                .background(isExpanded ? Color.black.opacity(0.55) : Color.clear, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .accessibilityIdentifier("reviewExpand")
        .accessibilityLabel(isExpanded ? L("원래 크기로") : L("크게 보기"))
    }
}
