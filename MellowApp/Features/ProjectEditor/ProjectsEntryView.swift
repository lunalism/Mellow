import PhotosUI
import SwiftUI

/// Phase 5 Projects screen (ADR-034 semantics, ADR-035 destination, ADR-036 two-action content;
/// final visual baseline per DESIGN.md): a dedicated pushed `프로젝트` screen holding one centered
/// group — small visual, state headline, supporting copy, compact primary `새 프로젝트 시작`, quiet
/// secondary `기존 프로젝트 불러오기` (enabled only while a saved Project exists, opening it directly
/// in the Editor). V1 keeps at most one editable saved Project, so there is no list, card or metadata.
///
/// STEP 5 transitional note: this screen is reached only through DEBUG/UI-test routing
/// (`.projectsEntry`). Production Camera `Projects` still opens the existing Recent Projects browser
/// until the new-project path has a real composition destination, so `새 프로젝트 시작` never becomes
/// a user-visible dead end.
struct ProjectsEntryView: View {
    @Bindable var model: ProjectsEntryModel
    /// The production Select-Clips boundary the view hosts (`.photosPicker`); nil under a test fake.
    var photosSelector: PhotosVideoSelector? = nil
    /// Optional representative image for the saved-Project state. Nothing supplies one yet (the
    /// Thumbnail slice will: canonical representative Project thumbnail → first usable clip thumbnail
    /// → placeholder); until then the screen deterministically shows the neutral placeholder.
    var representativeImage: UIImage? = nil

    private var content: ProjectsEntryContent {
        model.isLookupUnknown
            ? .unknownLookup
            : .resolve(hasSavedProject: model.hasSavedProject, representativeImage: representativeImage)
    }

    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize

    var body: some View {
        // Geometry-aware centering (same pattern as Permission Onboarding): the group takes the
        // available height below the navigation bar as a minimum and is centered inside it; if
        // Dynamic Type makes it taller, the minimum stops binding and the ScrollView simply scrolls.
        CoveredByPreparationSheet(isCovered: model.preparation != nil) {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    ProjectsEntryVisualView(visual: content.visual)
                        .padding(.bottom, 24)
                    Text(content.headline)
                        .mellowFont(.screenHeading, weight: .semibold)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("projectsEntryHeadline")
                        .padding(.bottom, 8)
                    // Supporting copy keeps `.label` (Mellow's secondary-text convention) so it
                    // clears the contrast audit at subheadline size; hierarchy comes from size.
                    Text(content.supporting)
                        .font(.subheadline)
                        .foregroundStyle(MellowDesignSystem.secondaryText)
                        // ADR-063 A7: at accessibility sizes the copy claims its full height first, never truncated.
                        .fixedSize(horizontal: false, vertical: accessibilityTextSize)
                        .accessibilityIdentifier("projectsEntrySupporting")
                        .padding(.bottom, 28)
                    ProjectsPrimaryButton(L("새 프로젝트 시작"), action: model.requestNewProject)
                        .disabled(!model.canStartNewProject)
                        .accessibilityHint(!model.canStartNewProject ? ""
                            : model.hasSavedProject
                            ? L("마지막으로 저장한 프로젝트를 교체하기 전에 확인을 요청합니다")
                            : L("영상을 골라 새 프로젝트를 시작합니다"))
                        .accessibilityIdentifier("startNewProject")
                        .padding(.bottom, 6)
                    // While the saved-Project lookup is unknown (D8.5a P5), opening is unavailable and the
                    // quiet slot holds the explicit reload action instead.
                    if model.isLookupUnknown {
                        ProjectsSecondaryButton(ProjectsEntryModel.UnknownLookupCopy.reloadAction, action: model.reload)
                            .accessibilityIdentifier("reloadProjects")
                    } else {
                        ProjectsSecondaryButton(L("기존 프로젝트 불러오기"), action: model.continueEditing)
                            .disabled(!model.hasSavedProject || model.isComposing)
                            .accessibilityHint(model.hasSavedProject ? L("저장된 프로젝트를 편집기에서 엽니다") : "")
                            .accessibilityIdentifier("loadExistingProject")
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        // ADR-042 R4 §1 Blocking Preparation Sheet (only with normalization items). In-hierarchy and modal so the
        // Retry / notice alerts that follow it never race a dismissing presentation.
        .overlay {
            if let progress = model.preparation {
                ImportPreparationSheet(progress: progress, isCancelling: model.isCancellingPreparation, cancel: model.cancelPreparation)
            }
        }
        // D7b §4: Back is unavailable while an operation runs or waits for `다시 시도` / `취소`.
        .navigationBarBackButtonHidden(model.isComposing)
        .navigationTitle(L("프로젝트"))
        .navigationBarTitleDisplayMode(.inline)
        // `.contain` keeps the content individually queryable under the screen identifier while
        // leaving the native navigation bar (Back) outside the group.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("projectsEntry")
        // ADR-036 Revision 1: a secondary, destructive action in an accessible menu — only with a saved Project.
        // App Store 1.0: the same menu always holds the Support and Privacy Policy links. The menu opens only while
        // the screen is idle. The two primary choices above are unchanged.
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Link(destination: ProjectsEntryModel.InfoLinks.support) {
                        Label(ProjectsEntryModel.InfoLinks.supportLabel, systemImage: "questionmark.circle")
                    }
                    .accessibilityIdentifier("supportLink")
                    Link(destination: ProjectsEntryModel.InfoLinks.privacyPolicy) {
                        Label(ProjectsEntryModel.InfoLinks.privacyPolicyLabel, systemImage: "hand.raised")
                    }
                    .accessibilityIdentifier("privacyPolicyLink")
                    if model.showsProjectDeletion {
                        Divider()
                        Button(ProjectsEntryModel.DeletionCopy.action, systemImage: "trash", role: .destructive, action: model.requestProjectDeletion)
                            .disabled(!model.canDeleteProject)
                            .accessibilityIdentifier("deleteProject")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .disabled(!model.canOpenMoreMenu)
                .accessibilityLabel(ProjectsEntryModel.DeletionCopy.menuLabel)
                .accessibilityIdentifier("projectsMoreMenu")
            }
        }
        // ADR-058 range step of Select Clips.
        .modifier(ImportRangeSelectionCover(session: model.rangeSelection, dismissed: model.rangeSelectionDismissed))
        .alert(ProjectsEntryModel.DeletionCopy.title, isPresented: Binding(
            get: { model.isDeletionConfirmationPresented },
            set: { if !$0 { model.cancelProjectDeletion() } }
        )) {
            Button(ProjectsEntryModel.DeletionCopy.cancel, role: .cancel, action: model.cancelProjectDeletion)
            Button(ProjectsEntryModel.DeletionCopy.confirm, role: .destructive) { model.confirmProjectDeletion() }
        } message: {
            Text(ProjectsEntryModel.DeletionCopy.message)
        }
        .alert(L("새 프로젝트를 시작할까요?"), isPresented: $model.isReplacementConfirmationPresented) {
            Button(L("취소"), role: .cancel, action: model.cancelReplacement)
            Button(L("새 프로젝트 만들기"), role: .destructive) { model.confirmReplacement() }
        } message: {
            Text(L("새 프로젝트를 만들면 마지막으로 저장한 프로젝트가 교체됩니다."))
        }
        .modifier(UnsavedExportWarningAlert(model: model))
        // One message per finished operation (never for cancel): failures, save outcomes, or the exclusion notice
        // after a confirmed save (whose `확인` then opens the new Project).
        .alert(
            model.compositionMessage?.title ?? "",
            isPresented: Binding(
                get: { model.compositionMessage != nil },
                set: { if !$0 { model.dismissCompositionMessage() } }
            ),
            presenting: model.compositionMessage
        ) { _ in
            Button(L("확인"), role: .cancel) { model.dismissCompositionMessage() }
        } message: { message in
            Text(message.message)
        }
        // An operation waiting for an explicit decision (R4 §3, CR shortage, D7b target unavailable). No auto-retry.
        .alert(
            model.retryPrompt?.title ?? "",
            isPresented: Binding(get: { model.retryPrompt != nil }, set: { _ in }),
            presenting: model.retryPrompt
        ) { _ in
            Button(ImportRetryPrompt.retryAction) { model.retryPreparation() }
            Button(ImportRetryPrompt.cancelAction, role: .cancel) { model.cancelPreparation() }
        } message: { prompt in
            Text(prompt.message)
        }
        .modifier(SelectClipsPickerHost(selector: photosSelector))
        .onAppear(perform: model.load)
    }
}

/// ADR-061 (owner-approved 2026-12-21): an unsaved completed video asks before the saved Project is replaced or deleted.
/// `취소` keeps the video and changes nothing; the destructive action discards it and continues the confirmed change.
private struct UnsavedExportWarningAlert: ViewModifier {
    let model: ProjectsEntryModel

    func body(content: Content) -> some View {
        content.alert(L(ExportCopy.projectChangeTitle), isPresented: Binding(
            get: { model.unsavedExportWarning != nil },
            set: { if !$0, model.unsavedExportWarning != nil { model.keepUnsavedExport() } }
        ), presenting: model.unsavedExportWarning) { warning in
            Button(L(ExportCopy.keepVideo), role: .cancel, action: model.keepUnsavedExport)
            Button(L(Self.discardAction(warning)), role: .destructive) { model.discardUnsavedExportAndContinue() }
        } message: { warning in
            Text(L(Self.warningMessage(warning)))
        }
    }

    private static func discardAction(_ warning: ProjectsEntryModel.UnsavedExportWarning) -> String {
        switch warning {
        case .replace: return ExportCopy.discardAndReplace
        case .delete: return ExportCopy.discardAndDelete
        }
    }

    private static func warningMessage(_ warning: ProjectsEntryModel.UnsavedExportWarning) -> String {
        switch warning {
        case .replace: return ExportCopy.replaceMessage
        case .delete: return ExportCopy.deleteMessage
        }
    }
}

/// The screen content below a Blocking Preparation Sheet. While the sheet is up the content is not rendered at all, so
/// nothing under the sheet can be reached by VoiceOver touch exploration (iPhone 12 walkthrough 2026-11-19 on 951925d:
/// the Editor's add button and clip names were read under the sheet). Simulator evidence for why hiding is not enough:
/// toggling `.accessibilityHidden` (also with `.opacity(0)`, a collapsed `.ignore` container, or per-element hiding)
/// on content that already existed left the Editor's Preview and dock elements in the accessibility tree; not rendering
/// it removed them. The opaque sheet covers the whole area, so nothing visible changes. The content is rebuilt when the
/// sheet goes away; view state that must survive (the Editor timeline scroll offset) lives in the session model.
struct CoveredByPreparationSheet<Content: View>: View {
    let isCovered: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        if isCovered {
            Color.clear.accessibilityHidden(true)
        } else {
            content()
        }
    }
}

/// ADR-042 Revision 4 §1: `영상을 준비하고 있어요` / `잠시만 기다려주세요.`, visible progress, `2/5` when several items
/// need preparation, and `취소`. Progress is the D7b §5 aggregate of real normalizer progress; reaching 100% does not
/// dismiss it — the attempt's outcome does.
struct ImportPreparationSheet: View {
    let progress: ImportPreparationProgress
    let isCancelling: Bool
    let cancel: () -> Void
    /// VoiceOver focus moves to the title when the sheet appears: an in-hierarchy overlay is not a system
    /// presentation, so without this VoiceOver would stay on (now hidden) content and never speak the sheet.
    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        ZStack {
            // Opaque: the contrast audit (and readers) must never see the screen below through it.
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(ImportPreparationCopy.title)
                    .mellowFont(.sectionHeading, weight: .semibold)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isTitleFocused)
                Text(ImportPreparationCopy.message)
                    .font(.subheadline)
                    .foregroundStyle(MellowDesignSystem.secondaryText)
                // One read-only accessibility element sized like a control, so the 4 pt bar is never judged as a tiny target.
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.systemGray5))
                    Capsule().fill(Color.primary).frame(width: 260 * progress.aggregate)
                }
                    .frame(width: 260, height: 4)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(ImportPreparationCopy.progressLabel)
                    .accessibilityValue(L("%lld%%", progress.percentValue))
                    .accessibilityIdentifier("preparationProgress")
                if let position = progress.positionLabel {
                    Text(position)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(MellowDesignSystem.secondaryText)
                        .accessibilityLabel(progress.positionAccessibilityLabel ?? position)
                        .accessibilityIdentifier("preparationPosition")
                }
                Button(action: cancel) {
                    Text(ImportPreparationCopy.cancelAction)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(minWidth: 88, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCancelling)
                // The explicit foreground above defeats the system's disabled dimming, so the cancelling state is shown
                // by reduced emphasis (not colour); VoiceOver reports it as dimmed through `.disabled`.
                .opacity(isCancelling ? 0.4 : 1)
                .accessibilityIdentifier("cancelPreparation")
            }
            .multilineTextAlignment(.center)
            .padding(24)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("preparationSheet")
        .onAppear { isTitleFocused = true }
        // Bounded progress announcements (position change, each new quarter); never per callback.
        .onChange(of: progress) { previous, current in
            if let text = ImportPreparationAnnouncement.update(from: previous, to: current) {
                AccessibilityNotification.Announcement(text).post()
            }
        }
    }
}

/// Hosts the system Photos picker for the production selector. Videos only; no library read
/// permission is requested (the picker runs out of process). Absent under test fakes.
private struct SelectClipsPickerHost: ViewModifier {
    let selector: PhotosVideoSelector?

    func body(content: Content) -> some View {
        if let selector {
            @Bindable var selector = selector
            content
                .photosPicker(
                    isPresented: $selector.isPresented,
                    selection: $selector.items,
                    selectionBehavior: selector.selectionBehavior,
                    matching: .videos,
                    preferredItemEncoding: .current
                )
                .onChange(of: selector.isPresented) { _, presented in
                    if !presented { selector.pickerDismissed() }
                }
        } else {
            content
        }
    }
}

/// Presentation state of the Projects screen: which top visual and which copy the two states show.
/// Pure and deterministic — no media policy lives here. The visual never claims an image exists
/// when none was supplied, and the no-Project state ignores any supplied image.
struct ProjectsEntryContent: Equatable {
    enum Visual: Equatable {
        case placeholder
        case image(UIImage)
    }

    let visual: Visual
    let headline: String
    let supporting: String

    /// The saved-Project lookup failed: the state is unknown, not "no Project" (ADR-050 050-D D8.5a P5).
    static let unknownLookup = ProjectsEntryContent(
        visual: .placeholder,
        headline: ProjectsEntryModel.UnknownLookupCopy.title,
        supporting: ProjectsEntryModel.UnknownLookupCopy.message
    )

    static func resolve(hasSavedProject: Bool, representativeImage: UIImage?) -> ProjectsEntryContent {
        guard hasSavedProject else {
            return ProjectsEntryContent(
                visual: .placeholder,
                headline: L("아직 프로젝트가 없어요"),
                supporting: L("촬영한 순간들을 골라\n첫 번째 Vlog를 만들어보세요.")
            )
        }
        return ProjectsEntryContent(
            visual: representativeImage.map(Visual.image) ?? .placeholder,
            headline: L("이어서 만들래요?"),
            supporting: L("마지막으로 저장한 프로젝트가 있어요.")
        )
    }
}

/// Small centered rounded-square visual anchor (80pt): a neutral placeholder with a film symbol, or
/// the supplied representative image aspect-filled and clipped. Display-only and not tappable. It is
/// wrapped in a `.contain` group so tests can find the slot by identifier while VoiceOver skips it —
/// the headline and supporting copy carry the meaning.
private struct ProjectsEntryVisualView: View {
    let visual: ProjectsEntryContent.Visual
    private let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        ZStack { artwork.accessibilityHidden(true) }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(visual == .placeholder ? "projectsEntryVisual-placeholder" : "projectsEntryVisual-image")
    }

    @ViewBuilder private var artwork: some View {
        Group {
            switch visual {
            case .placeholder:
                shape
                    .fill(Color(.tertiarySystemFill))
                    .overlay {
                        Image(systemName: "film")
                            .font(.title2)
                            .foregroundStyle(MellowDesignSystem.secondaryText)
                    }
            case .image(let image):
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 80, height: 80)
        .clipShape(shape)
    }
}

/// Compact primary action: `plus` + label, rounded rectangle (radius 16), ~52pt, ~260pt wide, on the
/// Mellow Signature Gradient (identical in Light and Dark — the brand anchor across appearances)
/// with the design system's near-black signature foreground for accessible contrast on every stop.
private struct ProjectsPrimaryButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.subheadline.weight(.semibold)).accessibilityHidden(true)
                Text(title).mellowFont(.primaryAction)
            }
            .foregroundStyle(MellowDesignSystem.signatureForeground)
            .padding(.horizontal, 24)
            // ADR-063 A7: at accessibility sizes the button may widen to the content column (at most 360pt) so the
            // label wraps less; ordinary sizes keep the approved 260pt.
            .frame(width: accessibilityTextSize ? nil : 260)
            .frame(maxWidth: accessibilityTextSize ? 360 : nil)
            .frame(minHeight: 52)
            .background(MellowDesignSystem.signatureGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(ProjectsPressableStyle())
        .accessibilityLabel(title)
    }
}

/// Quiet borderless text action with a 44pt target. Disabled keeps the same place and reads as
/// unavailable (reduced emphasis; the button trait reports "사용할 수 없음") without dropping below
/// the contrast audit — a custom style so the system styles' extra disabled dimming does not apply.
private struct ProjectsSecondaryButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isEnabled ? Color.primary : Color.primary.opacity(0.65))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(ProjectsPressableStyle())
    }
}

/// Neutral pressed feedback only; never dims disabled labels (contrast stays under our control).
private struct ProjectsPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}
