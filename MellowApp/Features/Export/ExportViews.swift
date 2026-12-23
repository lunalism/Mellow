import SwiftUI
import UIKit

/// Every user-facing Export string in one place (owner-approved 2026-12-21: concise, natural Korean). Framework error
/// text is never shown; each `ExportFailure` maps to fixed copy here.
enum ExportCopy {
    static let preparing = "영상을 준비하고 있어요"
    static let making = "영상을 만들고 있어요"
    static let adding = "사진 앱에 추가하고 있어요"
    static let cancel = "취소"
    static let ok = "확인"
    static let saveAgain = "다시 저장"
    static let shareAction = "공유하기"
    static let done = "완료"
    static let leave = "Back"
    static let saveToPhotos = "사진 앱에 저장"
    static let saveVideo = "영상 저장"
    static let saveVideoHint = "영상을 만들어 사진 앱에 저장해요."
    static let share = "공유"
    static let shareHint = "영상을 만들어 공유해요."
    static let cancelMaking = "영상 만들기 취소"
    static let leaveHint = "저장하지 않은 영상이 있어요."
    static let discard = "버리기"
    static let later = "나중에"

    // MARK: Recovery (an unsaved result left by an earlier session)

    static let recoveredTitle = "저장하지 않은 영상이 있어요"
    static let recoveredMessage = "저장하거나 공유할 수 있어요."

    static func recoveryProgress(_ remaining: Int) -> String { L("저장하지 않은 영상이 %lld개 더 있어요.", remaining) }

    // MARK: Project replace / delete warning (Projects screen)

    static let projectChangeTitle = "저장하지 않은 완성 영상이 있어요"
    static let replaceMessage = "새 프로젝트를 만들면 이전에 만든 영상이 삭제돼요.\n남기려면 먼저 저장하거나 공유해 주세요."
    static let deleteMessage = "프로젝트를 삭제하면 이전에 만든 영상도 삭제돼요.\n남기려면 먼저 저장하거나 공유해 주세요."
    static let keepVideo = "취소"
    static let discardAndReplace = "버리고 새로 만들기"
    static let discardAndDelete = "버리고 삭제"

    static func percent(_ fraction: Double) -> String { L("%lld%%", Int((fraction * 100).rounded(.down))) }

    static func resultTitle(_ status: ExportPhotosStatus) -> String {
        switch status {
        case .saved: return L("사진 앱에 저장했어요")
        case .failed: return L("사진 앱에 저장하지 못했어요")
        case .uncertain: return L("저장됐는지 확인하지 못했어요")
        case .notSaved: return L("영상을 만들었어요")
        }
    }

    static func resultMessage(_ status: ExportPhotosStatus) -> String {
        switch status {
        case .saved: return L("프로젝트는 그대로 남아 있어요.")
        case .failed(.notAuthorized): return L("설정에서 Mellow의 사진 추가를 허용한 뒤 다시 저장해 주세요.")
        case .failed(.failed): return L("만든 영상은 그대로 있어요. 다시 저장하거나 공유할 수 있어요.")
        case .uncertain: return L("사진 앱에서 먼저 확인해 주세요. 다시 저장하면 같은 영상이 하나 더 생길 수 있어요.")
        case .notSaved: return L("아직 사진 앱에 저장하지 않았어요.")
        }
    }

    static func failureTitle(_ failure: ExportFailure) -> String {
        switch failure {
        case .blocked(.empty): return L("내보낼 클립이 없어요")
        case .blocked(.unavailableClips): return L("사용할 수 없는 클립이 있어요")
        case .insufficientStorage, .storageFull: return L("저장 공간이 부족해요")
        case .storageUnknown: return L("저장 공간을 확인하지 못했어요")
        default: return L("영상을 만들지 못했어요")
        }
    }

    static func failureMessage(_ failure: ExportFailure) -> String {
        switch failure {
        case .blocked(.empty): return L("클립을 추가한 뒤 다시 시도해 주세요.")
        case .blocked(.unavailableClips), .clipMediaMissing, .clipMediaUnreadable, .clipVideoIncomplete:
            return L("읽을 수 없는 클립이 있어요. 클립을 교체하거나 삭제한 뒤 다시 시도해 주세요.")
        case .insufficientStorage(let required, let usable):
            let missing = ByteCountFormatter.string(fromByteCount: max(0, required - usable), countStyle: .file)
            return L("영상을 만들려면 %@가 더 필요해요. 공간을 확보한 뒤 다시 시도해 주세요.", missing)
        case .storageFull: return L("만드는 중에 공간이 부족해졌어요. 공간을 확보한 뒤 다시 시도해 주세요.")
        case .storageUnknown: return L("잠시 후 다시 시도해 주세요.")
        case .clipAudioUnavailable: return L("클립 소리를 읽지 못해 영상을 만들지 않았어요. 다시 시도해 주세요.")
        case .musicUnavailable: return L("배경 음악을 읽지 못해 영상을 만들지 않았어요. 다시 시도하거나 소리 편집에서 음악을 바꿔 주세요.")
        case .renderFailed, .cancelled: return L("다시 시도해 주세요.")
        }
    }

    static func confirmationTitle(_ confirmation: ExportConfirmation) -> String {
        switch confirmation {
        case .discardForNewExport, .discardOnDone: return L("저장하지 않은 영상을 버릴까요?")
        case .resave: return L("이미 사진 앱에 저장한 영상이에요")
        case .retryUncertain: return L("다시 저장할까요?")
        case .discardOnLeave: return L("저장하지 않은 영상이 있어요")
        }
    }

    static func confirmationMessage(_ confirmation: ExportConfirmation) -> String {
        switch confirmation {
        case .discardForNewExport: return L("바뀐 내용으로 새로 만들려면 이전에 만든 영상을 버려야 해요.")
        case .discardOnDone: return L("사진 앱에 저장하지 않은 영상은 사라져요.")
        case .resave: return L("한 번 더 저장할까요?")
        case .retryUncertain: return L("이전 저장이 끝났는지 확인하지 못했어요. 이미 저장됐다면 같은 영상이 하나 더 생겨요.")
        case .discardOnLeave: return L("나가면 만든 영상이 사라져요.")
        }
    }

    static func confirmationAction(_ confirmation: ExportConfirmation) -> String {
        switch confirmation {
        case .discardForNewExport: return L("버리고 새로 만들기")
        case .discardOnDone: return L("버리기")
        case .resave, .retryUncertain: return L("다시 저장")
        case .discardOnLeave: return L("버리고 나가기")
        }
    }

    static func isDestructive(_ confirmation: ExportConfirmation) -> Bool {
        switch confirmation {
        case .discardForNewExport, .discardOnDone, .discardOnLeave: return true
        case .resave, .retryUncertain: return false
        }
    }
}

/// `최종 확인` bottom actions (ADR-059 / ADR-061): `영상 저장` and `공유`.
struct FinalReviewActions: View {
    let isEnabled: Bool
    let save: () -> Void
    let share: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            action(L(ExportCopy.saveVideo), symbol: "square.and.arrow.down", identifier: "reviewSaveVideo", primary: true,
                   hint: L(ExportCopy.saveVideoHint), perform: save)
            action(L(ExportCopy.share), symbol: "square.and.arrow.up", identifier: "reviewShare", primary: false,
                   hint: L(ExportCopy.shareHint), perform: share)
                .frame(maxWidth: 120)
        }
        .padding(.horizontal, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func action(_ title: String, symbol: String, identifier: String, primary: Bool, hint: String,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.body.weight(.semibold))
                Text(title).mellowFont(.primaryAction, weight: .semibold).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(!isEnabled ? EditorWorkspace.disabledText
                             : primary ? MellowDesignSystem.signatureForeground : EditorWorkspace.primaryText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(primary && isEnabled ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.dock, in: Capsule())
            .overlay(Capsule().strokeBorder(primary && isEnabled ? Color.clear : EditorWorkspace.hairline, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

/// Blocking progress over the Editor while preparing, making (real fraction, `취소`) and adding to Photos (no cancel).
/// Nothing on it ends up in the video.
struct ExportProgressOverlay: View {
    let flow: ExportFlowModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("exportProgressTitle")
                    .accessibilityAddTraits(.isHeader)
                if case .making(let fraction) = flow.stage {
                    ProgressView(value: fraction)
                        .tint(MellowDesignSystem.signatureOrange500)
                        .accessibilityIdentifier("exportProgress")
                        .accessibilityLabel(L(ExportCopy.making))
                        .accessibilityValue(ExportCopy.percent(fraction))
                    Text(ExportCopy.percent(fraction))
                        .font(.subheadline).monospacedDigit()
                        .foregroundStyle(EditorWorkspace.secondaryText)
                        .accessibilityHidden(true)
                } else {
                    ProgressView()
                        .tint(EditorWorkspace.primaryText)
                        .accessibilityIdentifier("exportProgress")
                        .accessibilityLabel(title)
                }
                if flow.isRendering {
                    Button(action: flow.cancelRendering) {
                        Text(L(ExportCopy.cancel))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(EditorWorkspace.primaryText)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(EditorWorkspace.control, in: Capsule())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("exportCancel")
                    .accessibilityLabel(L(ExportCopy.cancelMaking))
                }
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(EditorWorkspace.dock, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("exportProgressPanel")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityAddTraits(.isModal)
    }

    private var title: String {
        switch flow.stage {
        case .making: return L(ExportCopy.making)
        case .addingToPhotos: return L(ExportCopy.adding)
        default: return L(ExportCopy.preparing)
        }
    }
}

/// The result panel (ADR-061): saved → `공유하기` / `완료`; not saved / failed / unknown → `다시 저장` / `공유하기` / `완료`.
/// Swiping it away keeps the result for this session.
struct ExportResultPanel: View {
    let flow: ExportFlowModel
    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize

    /// A recovered result that is not in Photos yet has its own title; an unknown save outcome keeps its warning.
    private func title(_ status: ExportPhotosStatus) -> String {
        flow.isRecovered && status != .saved && status != .uncertain ? L(ExportCopy.recoveredTitle) : ExportCopy.resultTitle(status)
    }

    private func message(_ status: ExportPhotosStatus) -> String {
        flow.isRecovered && status != .saved && status != .uncertain ? L(ExportCopy.recoveredMessage) : ExportCopy.resultMessage(status)
    }

    var body: some View {
        if accessibilityTextSize {
            // ADR-063 A5: the full-height sheet scrolls if the content still does not fit.
            ScrollView { content }.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }

    private var content: some View {
        let status = flow.result?.photos ?? .notSaved
        return VStack(spacing: 14) {
            Image(systemName: status == .saved ? "checkmark.circle.fill" : "exclamationmark.circle")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(status == .saved ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.primaryText)
                .accessibilityHidden(true)
            Text(title(status))
                .mellowFont(.sectionHeading, weight: .semibold)
                .foregroundStyle(EditorWorkspace.primaryText)
                .multilineTextAlignment(.center)
                // ADR-063 A5: at accessibility sizes the status title claims its full height first, never one cut line.
                .fixedSize(horizontal: false, vertical: accessibilityTextSize)
                .accessibilityIdentifier("exportResultTitle")
                .accessibilityAddTraits(.isHeader)
            Text(message(status))
                .font(.subheadline)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("exportResultMessage")
            if flow.isRecovered, flow.pendingRecoveryCount > 0 {
                Text(ExportCopy.recoveryProgress(flow.pendingRecoveryCount))
                    .font(.footnote)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("exportRecoveryRemaining")
            }
            VStack(spacing: 10) {
                if status != .saved {
                    button(L(status == .notSaved ? ExportCopy.saveToPhotos : ExportCopy.saveAgain), identifier: "exportSaveAgain",
                           primary: true, action: flow.retrySave)
                }
                button(L(ExportCopy.shareAction), identifier: "exportShare", primary: status == .saved, action: flow.shareResult)
                if flow.isRecovered && status != .saved {
                    // Recovery: an explicit discard (asks first) or keep it for later; nothing is removed by `나중에`.
                    HStack(spacing: 10) {
                        button(L(ExportCopy.later), identifier: "exportLater", primary: false, action: flow.postponeRecovery)
                        button(L(ExportCopy.discard), identifier: "exportDiscard", primary: false, action: flow.done)
                    }
                } else {
                    button(L(ExportCopy.done), identifier: "exportDone", primary: false, action: flow.done)
                }
            }
            .padding(.top, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("exportResultPanel")
    }

    private func button(_ title: String, identifier: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .mellowFont(.primaryAction, weight: .semibold)
                .foregroundStyle(primary ? MellowDesignSystem.signatureForeground : EditorWorkspace.primaryText)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(primary ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.control, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(EditorTextButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }
}

/// Presents the iOS share sheet for the result file from the top-most controller (it may sit over the result panel).
/// Redundant video-saving activities are excluded (owner-approved 2026-12-21): `영상 저장` is the one Photos path, so
/// "saved" is never shown for a save Mellow did not make.
@MainActor
enum ExportShareSheet {
    static let excludedActivityTypes: [UIActivity.ActivityType] = [.saveToCameraRoll]

    static func present(_ url: URL, completion: @escaping () -> Void) {
        guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController else {
            completion()
            return
        }
        var top = root
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.excludedActivityTypes = excludedActivityTypes
        controller.completionWithItemsHandler = { _, _, _, _ in completion() }
        controller.popoverPresentationController?.sourceView = top.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 60, width: 1, height: 1)
        top.present(controller, animated: true)
    }
}

/// Attaches the whole Export presentation (progress, result panel, share sheet, failure and confirmation alerts) to the
/// Editor. `leave` closes the Editor after a confirmed discard on leaving.
struct ExportFlowPresentation: ViewModifier {
    let flow: ExportFlowModel
    let leave: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize

    /// ADR-063 A5: the result panel's heights — the approved half sheet at ordinary sizes, full height at accessibility sizes.
    static func resultDetents(accessibilityTextSize: Bool) -> Set<PresentationDetent> {
        accessibilityTextSize ? [.large] : [.medium]
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if flow.isBusy { ExportProgressOverlay(flow: flow) }
            }
            .sheet(isPresented: Binding(get: { flow.stage == .result }, set: { if !$0 { flow.closeResultPanel() } })) {
                ExportResultPanel(flow: flow)
                    // ADR-063 A5: at accessibility sizes the panel opens at full height; ordinary sizes keep the half sheet.
                    .presentationDetents(Self.resultDetents(accessibilityTextSize: accessibilityTextSize))
                    .presentationDragIndicator(.visible)
                    .presentationBackground(EditorWorkspace.canvas)
                    .environment(\.colorScheme, .dark)
                    .alert(flow.confirmation.map(ExportCopy.confirmationTitle) ?? "", isPresented: confirmationShown(inPanel: true),
                           presenting: flow.confirmation, actions: confirmationActions, message: confirmationMessage)
            }
            .alert(flow.confirmation.map(ExportCopy.confirmationTitle) ?? "", isPresented: confirmationShown(inPanel: false),
                   presenting: flow.confirmation, actions: confirmationActions, message: confirmationMessage)
            .alert(flow.failure.map(ExportCopy.failureTitle) ?? "",
                   isPresented: Binding(get: { flow.failure != nil }, set: { if !$0 { flow.failure = nil } }),
                   presenting: flow.failure) { _ in
                Button(L(ExportCopy.ok), role: .cancel) { flow.failure = nil }
            } message: { failure in
                Text(ExportCopy.failureMessage(failure))
            }
            .onChange(of: flow.sharingURL) { _, url in
                guard let url else { return }
                ExportShareSheet.present(url) { flow.shareEnded() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { flow.appDidEnterBackground() }
            }
            .onChange(of: flow.stage) { old, new in
                switch (old, new) {
                case (_, .making) where !Self.isMaking(old):
                    AccessibilityNotification.Announcement(L(ExportCopy.making)).post()
                case (_, .result):
                    if let status = flow.result?.photos {
                        let recovered = flow.isRecovered && status != .saved && status != .uncertain
                        AccessibilityNotification.Announcement(recovered ? L(ExportCopy.recoveredTitle) : ExportCopy.resultTitle(status)).post()
                    }
                default: break
                }
            }
    }

    private static func isMaking(_ stage: ExportStage) -> Bool {
        if case .making = stage { return true }
        return false
    }

    /// One alert host at a time: inside the result panel while it is up, otherwise on the Editor.
    private func confirmationShown(inPanel: Bool) -> Binding<Bool> {
        Binding(get: { flow.confirmation != nil && (flow.stage == .result) == inPanel },
                set: { if !$0, flow.confirmation != nil { flow.dismissConfirmation() } })
    }

    @ViewBuilder
    private func confirmationActions(_ confirmation: ExportConfirmation) -> some View {
        Button(L(ExportCopy.cancel), role: .cancel) { flow.dismissConfirmation() }
        Button(ExportCopy.confirmationAction(confirmation), role: ExportCopy.isDestructive(confirmation) ? .destructive : nil) {
            flow.confirm(confirmation)
            if confirmation == .discardOnLeave { leave() }
        }
    }

    private func confirmationMessage(_ confirmation: ExportConfirmation) -> some View {
        Text(ExportCopy.confirmationMessage(confirmation))
    }
}
