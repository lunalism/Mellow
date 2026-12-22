import AVFoundation
import SwiftUI

/// Loads the requested Project once and presents the editor, or a minimal recoverable unavailable
/// state if it no longer exists. Mirrors `CameraDestination`'s load-once pattern so the model is
/// never rebuilt during SwiftUI body evaluation.
///
/// The load waits its turn in the shared lifecycle gate (ADR-039): a pending-Clip cleanup pass for
/// this Project that is still removing files or finalizing rows finishes first, so the Editor never
/// starts from an intermediate snapshot that a later autosave would write back. The route is already
/// on the stack while this waits, so no NEW pass can start for the Project meanwhile.
struct ProjectEditorDestination: View {
    let projectID: UUID
    @Environment(AppEnvironment.self) private var environment
    @State private var model: ProjectEditorModel?
    /// Editor preview playback (ADR-052); created with the model, lives as long as this route.
    @State private var preview: EditorPreviewController?
    /// Trim preview (Phase 7): one Clip over its editable range, used only while the edit mode is open.
    @State private var trimPreview: TrimPreviewController?
    /// Phase 9 Export · Photos save · Share for this Editor session (ADR-061).
    @State private var exportFlow: ExportFlowModel?
    @State private var unavailable = false

    var body: some View {
        Group {
            if let model {
                ProjectEditorView(model: model, preview: preview, trimPreview: trimPreview, photosSelector: environment.editorPhotosSelector,
                                  returnToProjects: {
                                      // Reconciliation (ADR-050 050-D D8.5a P2): back to the screen below; reopening goes
                                      // through this gated load again with an empty session history.
                                      environment.router.leaveProjectEditor(projectID)
                                  },
                                  exportFlow: exportFlow,
                                  leaveEditor: { environment.router.leaveProjectEditor(projectID) })
            } else if unavailable {
                ProjectEditorUnavailableView()
            } else {
                ProgressView().accessibilityLabel(L("Loading project")).accessibilityIdentifier("projectEditorLoading")
            }
        }
        .task(id: projectID) {
            guard model == nil, !unavailable else { return }
            do {
                let loaded = try await environment.projectLifecycle.withExclusiveAccess {
                    try environment.projectRepository.project(id: projectID)
                }
                guard !Task.isCancelled else { return }
                if let project = loaded {
                    model = ProjectEditorModel(
                        project: project,
                        repository: environment.projectRepository,
                        thumbnails: environment.clipThumbnails,
                        acquisition: environment.editorClipAcquisition,
                        availability: environment.clipAvailability,
                        lifecycle: environment.projectLifecycle,
                        trimMedia: environment.clipTrimMedia
                    )
                    trimPreview = TrimPreviewController(builder: environment.previewCompositionBuilder, usage: environment.previewMediaUsage)
                    let controller = EditorPreviewController(builder: environment.previewCompositionBuilder, usage: environment.previewMediaUsage)
                    // Playback moving into another Clip moves the Editor selection with it (ADR-052).
                    weak let editor = model
                    weak let scrubbed = controller
                    controller.onActiveClipChange = { clipID in
                        guard let editor else { return }
                        let before = editor.selectedClipID
                        editor.select(clipID)
                        // The follow scroll starts in the same UI update as the highlight and counter; during a
                        // live scrub it is an unanimated jump.
                        let live = scrubbed?.isLiveScrubbing ?? false
                        if PreviewSyncMode.current.followsInSameUpdate || live, editor.selectedClipID != before {
                            editor.followSelectionNow?(live)
                        }
                    }
                    preview = controller
                    let flow = environment.makeExportFlow()
                    exportFlow = flow
                    // An unresolved result left by an earlier session (relaunch, reopened Editor) is kept, not deleted.
                    Task { await flow.restore() }
                    #if DEBUG
                    if let hold = environment.uiTestEditorGateHoldMilliseconds {
                        let gate = environment.projectLifecycle
                        model?.debugBeforeEditGate = {
                            let holder = Task { @MainActor in
                                await gate.withExclusiveAccess { try? await Task.sleep(for: .milliseconds(hold)) }
                            }
                            // The holder owns the gate before the edit queues behind it.
                            while !gate.isHeld { await Task.yield() }
                            _ = holder
                        }
                    }
                    #endif
                    #if DEBUG
                    MellowLog.app.info("Project editor loaded \(project.id.uuidString, privacy: .public) clips=\(project.clips.count, privacy: .public) total=\(ClipDurationText.string(project.totalDuration), privacy: .public)")
                    // Physical-review aid (ADR-040 fixture flow): the active Clip identities in logical
                    // order, so a tester can name the disposable Clip for `-uiTestRemoveActiveClipMedia=`.
                    MellowLog.app.info("Project editor active clips \(project.clips.map(\.id.uuidString).joined(separator: ","), privacy: .public)")
                    #endif
                } else {
                    unavailable = true
                }
            } catch {
                unavailable = true
            }
        }
    }
}

/// Phase 5 Project Editor (ADR-034): an immersive dark media workspace — a dominant Portrait Preview
/// canvas above a persistent bottom editing dock with the ordered clip timeline. Clips can be
/// selected and reordered (long press + drag, or the accessibility Move actions) with autosave. ADR-052
/// preview: the canvas plays the Project's shared composition, driven by the transport row above the dock.
struct ProjectEditorView: View {
    @Bindable var model: ProjectEditorModel
    /// Preview playback; nil only where no player is wanted.
    var preview: EditorPreviewController? = nil
    #if DEBUG
    @State private var debugHoldScrubStarted = false
    #endif
    /// Trim preview of the edit mode (Phase 7); nil only where no player is wanted.
    var trimPreview: TrimPreviewController? = nil
    /// A finger is moving / resizing / pinching the Framing crop: the draft preview is rebuilt once it ends.
    @State private var framingInteracting = false
    /// The nested caption editor's text field has focus (keyboard up).
    @FocusState private var captionTextFocused: Bool
    /// ADR-057 Sound: the music picker sheet, its audition player, and whether preview playback resumes when it closes.
    @State private var musicPickerShown = false
    @State private var audition = MusicAuditionPlayer()
    @State private var resumeAfterPicker = false
    /// ADR-059 `최종 확인`: the expanded (larger) preview, and the selection to restore when leaving the stage.
    @State private var reviewExpanded = false
    @State private var selectionBeforeReview: UUID?
    /// ADR-059 dock `삭제` confirmation.
    @State private var deleteConfirmationShown = false
    /// The production Add Clips boundary the view hosts (`.photosPicker`); nil under a test fake.
    var photosSelector: PhotosVideoSelector? = nil
    /// `프로젝트 화면으로`: leaves the Editor (reconciliation required).
    var returnToProjects: () -> Void = {}
    /// Phase 9 export flow; nil where no export is wanted (tests).
    var exportFlow: ExportFlowModel? = nil
    /// Leaves the Editor for the Projects screen (after a confirmed discard of an unsaved export).
    var leaveEditor: () -> Void = {}
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        chrome
        .navigationTitle(L("Project"))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(EditorPhotosPickerHost(selector: photosSelector))
        // Preview (ADR-052): the plan follows the committed state; a selection change moves playback; any
        // editing interaction holds it; leaving the foreground pauses; leaving the screen releases the media.
        .onAppear { preview?.update(plan: previewPlan, selectedClipID: model.selectedClipID) }
        .onChange(of: previewPlan) { _, plan in
            // The full preview is suspended while the edit mode is open; it reloads when the mode closes.
            guard model.editSession == nil else { return }
            preview?.update(plan: plan, selectedClipID: model.selectedClipID)
        }
        // Framing (Phase 7 C-1): the paused frame under the crop follows the playhead; the playable composition
        // follows the framing draft once a manipulation ends (never rebuilt per finger move).
        .task(id: FramingFrameKey(sessionID: model.editSession?.id, presented: isFramingPresented,
                                  time: trimPreview?.currentTime ?? .zero)) {
            guard isFramingPresented, let trimPreview, let session = model.editSession, let selection = session.selection else { return }
            let latest = CMTimeSubtract(selection.end.asCMTime, TrimPreviewController.halfFrame)
            let time = CMTimeMaximum(selection.start.asCMTime, CMTimeMinimum(trimPreview.currentTime, latest))
            model.loadFramingFrame(at: time, maximumPixelSize: ClipThumbnailPixelSize(width: 1080, height: 1920))
        }
        .onChange(of: model.editSession?.framing) { _, _ in
            guard !framingInteracting else { return }
            loadTrimPreview()
        }
        .onChange(of: framingInteracting) { _, interacting in
            guard !interacting else { return }
            loadTrimPreview()
        }
        // A new caption starts with its text field focused; an existing one opens with the style options visible.
        .onChange(of: model.editSession?.captionEditor?.captionID) { _, captionID in
            guard captionID != nil else {
                captionTextFocused = false
                return
            }
            captionTextFocused = model.editSession?.captionEditor?.isNew == true
        }
        .onChange(of: model.editSession?.id) { _, sessionID in
            if sessionID == nil {
                trimPreview?.suspend()
                preview?.update(plan: previewPlan, selectedClipID: model.selectedClipID)
            } else {
                loadTrimPreview()
            }
        }
        .onChange(of: model.selectedClipID) { _, clipID in
            guard let preview, let clipID, clipID != preview.activeClipID else { return }
            preview.selectClip(clipID)
        }
        .onChange(of: model.holdsPreviewPlayback, initial: true) { _, held in preview?.setHeldByEditing(held) }
        // ADR-057: the committed levels (or the Sound draft) play live; `현재 클립 반복` loops the selected Clip.
        .onChange(of: audioLevels, initial: true) { _, levels in preview?.setAudioLevels(levels) }
        .onChange(of: soundLoopClipID, initial: true) { _, clipID in preview?.setLoopClip(clipID) }
        // ADR-058 range step of Add / Replace.
        .modifier(ImportRangeSelectionCover(session: model.rangeSelection, dismissed: model.rangeSelectionDismissed))
        .sheet(isPresented: $musicPickerShown, onDismiss: musicPickerDismissed) {
            MusicPickerSheet(selectedTrackID: model.soundSession?.musicTrackID, audition: audition,
                             choose: chooseMusic, close: { musicPickerShown = false })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(white: 0.11))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                preview?.appDidLeaveForeground()
                trimPreview?.appDidLeaveForeground()
                audition.stop()
            }
        }
        .onDisappear {
            preview?.suspend()
            trimPreview?.suspend()
            exportFlow?.editorClosed()
        }
        .modifier(OptionalExportPresentation(flow: exportFlow, leave: leaveEditor))
        // `.contain` keeps the preview / dock / timeline individually queryable under the container
        // identifier (a bare identifier would swallow them).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("projectEditor")
    }

    /// The workspace with its navigation bar, alerts and data hooks (split from `body` for the type checker).
    private var chrome: some View {
        workspace
        .toolbar { editorToolbar }
        .padding(.top, 8)
        .background(EditorWorkspace.canvas.ignoresSafeArea())
        // One subtle haptic per reorder-mode activation (long press succeeded); nothing on drop.
        .sensoryFeedback(.impact(weight: .light), trigger: model.reorderActivationCount)
        // Recoverable autosave failure (the state was already rolled back); same alert style as
        // the Projects screen. The user simply tries again.
        .alert(
            model.editorMessage?.title ?? "",
            isPresented: Binding(
                get: { model.editorMessage != nil },
                set: { if !$0 { model.editorMessage = nil } }
            ),
            presenting: model.editorMessage
        ) { _ in
            Button(L("확인"), role: .cancel) { model.editorMessage = nil }
        } message: { message in
            Text(message.message)
        }
        // Reconciliation required (ADR-050 050-D D8.5a P2 / Editor decisions 2026-10-05): the one action
        // leaves for Projects; the locked timeline stays behind it and is never presented as saved.
        .alert(
            model.reconciliation?.title ?? "",
            isPresented: Binding(get: { model.reconciliation != nil }, set: { _ in }),
            presenting: model.reconciliation
        ) { _ in
            Button(EditorReconciliation.returnAction, action: returnToProjects)
        } message: { reconciliation in
            Text(reconciliation.message)
        }
        // Phase 6 Add / Replace (D7b): the Blocking Preparation Sheet and the explicit Retry decision.
        .overlay {
            if let progress = model.importPreparation {
                ImportPreparationSheet(progress: progress, isCancelling: model.isCancellingImport, cancel: model.cancelImport)
            }
        }
        .alert(
            model.importRetryPrompt?.title ?? "",
            isPresented: Binding(get: { model.importRetryPrompt != nil }, set: { _ in }),
            presenting: model.importRetryPrompt
        ) { _ in
            Button(ImportRetryPrompt.retryAction) { model.retryImport() }
            Button(ImportRetryPrompt.cancelAction, role: .cancel) { model.cancelImport() }
        } message: { prompt in
            Text(prompt.message)
        }
        // A success reached through `다시 시도` gets the same announcement as a first-attempt success.
        .onChange(of: model.completedRetryImport) { _, completion in
            guard let completion else { return }
            if completion.replaced {
                AccessibilityNotification.Announcement(L("클립을 교체했어요. 실행 취소할 수 있어요.")).post()
            } else {
                AccessibilityNotification.Announcement(L("클립 %lld개를 추가했어요.", completion.count)).post()
            }
        }
        // Leaving the Editor is unavailable while an edit is being committed or an import operation runs / waits
        // (D7b §4; not a general late-result policy).
        .navigationBarBackButtonHidden(model.isNavigationLocked || model.editSession != nil || model.soundSession != nil
                                       || model.stage != .video || model.orderDraft != nil || exportFlow?.hasUnsavedResult == true)
        .toolbar(model.stage == .review && reviewExpanded ? .hidden : .visible, for: .navigationBar)
        .statusBarHidden(model.stage == .review && reviewExpanded)
        // ADR-059 dock `삭제`: confirmed first; Undo restores the Clip.
        .alert(L("클립을 삭제할까요?"), isPresented: $deleteConfirmationShown) {
            Button(L("취소"), role: .cancel) {}
            Button(L("삭제"), role: .destructive, action: deleteSelectedClip)
        } message: {
            Text(L("이 클립을 빼고 남은 클립을 이어 붙여요. 실행 취소로 복구할 수 있어요."))
        }
        // Editor-only workspace appearance: the subtree and its navigation bar render dark whatever
        // the app appearance is; nothing global changes (Projects / Camera are untouched).
        .environment(\.colorScheme, .dark)
        .toolbarBackground(EditorWorkspace.canvas, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        // Thumbnail work lives in the model / service, never in body evaluation. `.task` cancels the
        // load when the screen leaves, so no generation outlives it.
        // Re-run whenever the active clip SET changes (Add / Delete / Undo / Redo / Replace): the
        // model re-derives availability, then requests only the thumbnails that are not ready. The key
        // is order-independent, so a reorder or a pure selection change never re-runs it (ADR-040 §6).
        .task(id: ThumbnailLoadKey(scale: displayScale, sources: model.thumbnailLoadIdentity)) {
            await model.loadThumbnails(displayScale: displayScale)
        }
        #if DEBUG
        // UI-test hook only (`-uiTestHoldScrub=<seconds>:<ms>,…`): drives the preview scrubber's own live-drag
        // path (begin → positions → release) with the finger notionally held between steps, so the timeline can
        // be measured mid-drag. Moves the preview position only; never compiled into Release.
        .task(id: preview?.canScrub == true) { await holdScrubIfRequested() }
        #endif
    }

    private var workspace: some View {
        CoveredByPreparationSheet(isCovered: model.importPreparation != nil) {
        VStack(spacing: 8) {
            let editing = model.editSession != nil
            ProjectPreviewCanvas(
                orientation: model.project.orientation,
                selectedClip: model.selectedClip,
                selectedPosition: selectedPosition,
                isSelectedClipUnavailable: model.isSelectedClipUnavailable,
                canReplace: model.canReplaceSelectedClip,
                isReplacing: model.isReplacingClip,
                replace: replaceSelectedClip,
                // `클립 교체` is a `영상 편집` action (the edit mode offers only `삭제` for an unavailable Clip).
                showsReplace: !editing && model.stage == .video && model.orderDraft == nil,
                player: editing ? trimPreview?.engine.player : preview?.engine.player,
                showsVideo: editing ? showsTrimVideo && !(isFramingPresented && model.framingFrame != nil) : showsPreviewVideo,
                framingEditor: isFramingToolActive ? AnyView(
                    ClipFramingEditor(model: model, image: model.framingFrame, isPlaying: trimPreview?.isPlaying == true,
                                      pausePlayback: { trimPreview?.pause() }, isInteracting: $framingInteracting)
                ) : nil,
                captionOverlay: captionOverlay
            )
            .overlay {
                if model.stage == .sound, model.soundSession != nil { SoundClipNavigation(model: model) }
            }
            .overlay(alignment: .topTrailing) {
                if model.stage == .review, reviewExpanded {
                    ReviewExpandButton(isExpanded: true, action: toggleReviewExpanded).padding(8)
                }
            }
            // While typing a caption, a tap on the preview closes the keyboard (otherwise this gesture is off).
            .simultaneousGesture(TapGesture().onEnded { captionTextFocused = false }, including: captionTextFocused ? .all : .subviews)
            if editing {
                ClipEditPanel(model: model, trimPreview: trimPreview, delete: deleteEditingClip, captionTextFocused: $captionTextFocused)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            } else if model.stage == .sound, let session = model.soundSession {
                SoundEditPanel(model: model, session: session, preview: preview, openPicker: openMusicPicker)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            } else if model.stage == .review {
                // `최종 확인` (ADR-059): the whole current Project from its start; no tools, selection or timeline.
                if let preview {
                    PreviewTransportBar(controller: preview)
                }
                if !reviewExpanded {
                    FinalReviewActions(isEnabled: exportFlow != nil && exportFlow?.isBusy == false && model.canLeaveReview,
                                       save: { startExport(.saveToPhotos) }, share: { startExport(.share) })
                        .padding(.horizontal, 10)
                        .padding(.bottom, 6)
                }
            } else if model.orderDraft != nil {
                ClipOrderPanel(model: model)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            } else {
                if let preview {
                    PreviewTransportBar(controller: preview)
                }
                EditorTimelineDock(model: model, editTool: beginEditing(tool:), order: beginOrdering, delete: confirmDelete,
                                   addClips: addClips, followsTimelineImmediately: preview?.isLiveScrubbing ?? false)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            }
        }
        }
        // Session Undo / Redo (ADR-038): always present top-trailing, enabled by history
        // availability. The history lives in the model for this Editor session only.
    }

    @ToolbarContentBuilder
    private var editorToolbar: some ToolbarContent {
            if let editor = model.editSession?.captionEditor {
                // Nested caption editor (B-1): `취소` / `자막 추가` or `자막 편집` (`클립 n / N`) / `적용`.
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: cancelCaptionEditor) {
                        Text(L("취소"))
                            .font(.body)
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(EditorWorkspace.primaryText)
                            .padding(.horizontal, 6)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("captionCancel")
                    .accessibilityLabel(L("자막 편집 취소"))
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(editor.isNew ? L("자막 추가") : L("자막 편집"))
                            .mellowFont(.stageHeading)
                            .foregroundStyle(EditorWorkspace.primaryText)
                        Text(L("클립 %lld / %lld", selectedPosition ?? 0, model.orderedClips.count))
                            .font(.caption2).monospacedDigit()
                            .foregroundStyle(EditorWorkspace.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("captionEditorTitle")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: applyCaptionEditor) {
                        Text(L("적용"))
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(MellowDesignSystem.signatureForeground)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 32)
                            .background(MellowDesignSystem.signatureOrange500, in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .accessibilityIdentifier("captionApply")
                    .accessibilityLabel(L("적용"))
                }
            } else if model.stage == .sound {
                // `소리 편집` (ADR-059): `이전` / `소리 편집` (`클립 n / N`) / `다음`; leaving applies the draft once.
                ToolbarItem(placement: .topBarLeading) {
                    EditorStageBackButton(isEnabled: model.canLeaveSound, hint: L("소리 설정을 그대로 두고 영상 편집으로 돌아가요."),
                                          action: { leaveSound(to: .video) })
                }
                ToolbarItem(placement: .principal) {
                    EditorStageTitle(title: L("소리 편집"), identifier: "soundTitle", position: model.selectedClipPosition)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditorStagePrimaryButton(title: L("다음"), identifier: "stageNext", isEnabled: model.canLeaveSound,
                                             hint: L("최종 확인으로 이동해요."), action: { leaveSound(to: .review) })
                }
            } else if model.stage == .review {
                // `최종 확인` (ADR-059): `이전` / `최종 확인` / `크게 보기`.
                ToolbarItem(placement: .topBarLeading) {
                    EditorStageBackButton(isEnabled: model.canLeaveReview, hint: L("소리 편집으로 돌아가요."), action: leaveReview)
                }
                ToolbarItem(placement: .principal) {
                    EditorStageTitle(title: L("최종 확인"), identifier: "reviewTitle")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ReviewExpandButton(isExpanded: false, action: toggleReviewExpanded)
                }
            } else if model.orderDraft != nil {
                // `순서` tool (ADR-059): `취소` / `순서 변경` (`클립 n / N`) / `완료`.
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: model.cancelOrdering) {
                        Text(L("취소"))
                            .font(.body)
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(EditorWorkspace.primaryText)
                            .padding(.horizontal, 6)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .disabled(model.isNavigationLocked)
                    .accessibilityIdentifier("orderCancel")
                    .accessibilityLabel(L("순서 변경 취소"))
                }
                ToolbarItem(placement: .principal) {
                    EditorStageTitle(title: L("순서 변경"), identifier: "orderTitle", position: model.selectedClipPosition)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditorStagePrimaryButton(title: L("완료"), identifier: "orderDone", isEnabled: !model.isNavigationLocked, action: commitOrdering)
                }
            } else if model.editSession != nil {
                // Edit mode (B layout): `취소` / `클립 n / N` / `완료`; Back and Undo / Redo are not offered.
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: cancelEditing) {
                        Text(L("취소"))
                            .font(.body)
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(model.canCancelEditing ? EditorWorkspace.primaryText : EditorWorkspace.disabledText)
                            .padding(.horizontal, 6)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .disabled(!model.canCancelEditing)
                    .accessibilityIdentifier("clipEditCancel")
                    .accessibilityLabel(L("취소"))
                }
                ToolbarItem(placement: .principal) {
                    Text(L("클립 %lld / %lld", selectedPosition ?? 0, model.orderedClips.count))
                        .mellowFont(.stageHeading, monospacedDigits: true)
                        .foregroundStyle(EditorWorkspace.primaryText)
                        .accessibilityIdentifier("clipEditTitle")
                        .accessibilityLabel(L("%lld개 중 %lld번째 클립 편집", model.orderedClips.count, selectedPosition ?? 0))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: commitEditing) {
                        Text(L("완료"))
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(model.canCommitEditing ? MellowDesignSystem.signatureForeground : EditorWorkspace.disabledText)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 32)
                            .background(model.canCommitEditing ? MellowDesignSystem.signatureOrange500 : Color.clear, in: Capsule())
                            .overlay(Capsule().strokeBorder(model.canCommitEditing ? Color.clear : EditorWorkspace.hairline, lineWidth: 1))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(EditorTextButtonStyle())
                    .disabled(!model.canCommitEditing)
                    .accessibilityIdentifier("clipEditDone")
                    .accessibilityLabel(L("완료"))
                }
            } else {
            // `영상 편집` (ADR-059): Back (to Projects) and Undo / Redo / `영상 편집` (`클립 n / N`) / `다음`.
            ToolbarItemGroup(placement: .topBarLeading) {
                if exportFlow?.hasUnsavedResult == true {
                    // ADR-061: with an unsaved export the system Back is replaced so leaving can ask first.
                    EditorLeaveButton(isEnabled: !model.isNavigationLocked, action: requestLeave)
                }
                EditorHistoryButton(symbol: "arrow.uturn.backward", label: L("실행 취소"), identifier: "editorUndo",
                                    hint: model.undoTarget.map { L("%@ 실행 취소", $0.description) }, isEnabled: model.canUndo, action: undo)
                EditorHistoryButton(symbol: "arrow.uturn.forward", label: L("다시 실행"), identifier: "editorRedo",
                                    hint: model.redoTarget.map { L("%@ 다시 실행", $0.description) }, isEnabled: model.canRedo, action: redo)
            }
            ToolbarItem(placement: .principal) {
                // Under the Preparation Sheet nothing of the Editor is reachable (D7b isolation): the bar item is not
                // covered by the sheet's in-hierarchy overlay, so the Clip counter is withdrawn while it is up.
                EditorStageTitle(title: L("영상 편집"), identifier: "videoStageTitle",
                                 position: model.importPreparation == nil ? model.selectedClipPosition : nil)
                    .accessibilityHidden(model.importPreparation != nil)
            }
            ToolbarItem(placement: .topBarTrailing) {
                EditorStagePrimaryButton(title: L("다음"), identifier: "stageNext", isEnabled: model.canAdvanceFromVideo,
                                         hint: L("소리 편집으로 이동해요."), action: advanceToSound)
            }
            }
    }

    #if DEBUG
    private func holdScrubIfRequested() async {
        let prefix = "-uiTestHoldScrub="
        guard let preview, preview.canScrub, !debugHoldScrubStarted,
              let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }) else { return }
        let steps: [(seconds: Double, milliseconds: Int)] = argument.dropFirst(prefix.count).split(separator: ",").compactMap {
            let parts = $0.split(separator: ":")
            guard parts.count == 2, let seconds = Double(parts[0]), let milliseconds = Int(parts[1]) else { return nil }
            return (seconds, milliseconds)
        }
        guard !steps.isEmpty else { return }
        debugHoldScrubStarted = true
        // Let the strip measure its cells and settle first.
        try? await Task.sleep(for: .milliseconds(1500))
        preview.beginScrub()
        for step in steps {
            preview.scrub(toSeconds: step.seconds)
            try? await Task.sleep(for: .milliseconds(step.milliseconds))
        }
        preview.endScrub()
    }

    #endif
    /// `영상 저장` / `공유`: the preview stops where it is; the export starts from a fresh snapshot of the committed state.
    private func startExport(_ intent: ExportIntent) {
        preview?.pause()
        exportFlow?.start(intent, project: model.project, availability: model.availabilityByClipID)
    }

    private func requestLeave() {
        guard let exportFlow else { return leaveEditor() }
        if exportFlow.requestLeave() { leaveEditor() }
    }

    private var previewPlan: PreviewPlan {
        // The Sound screen previews its draft music; otherwise the committed one (ADR-057).
        let music = model.soundSession != nil ? model.soundSession?.musicTrackID : model.project.music?.trackID
        return PreviewPlan.make(projectID: model.project.id, orientation: model.project.orientation, clips: model.committedClips,
                                availability: model.availabilityByClipID, selectedClipID: model.selectedClipID, musicTrackID: music)
    }

    private var audioLevels: PreviewAudioLevels {
        model.soundSession?.levels ?? PreviewAudioLevels(clips: model.committedClips, music: model.project.music)
    }

    private var soundLoopClipID: UUID? {
        guard let session = model.soundSession, session.repeatsCurrentClip else { return nil }
        return model.selectedClipID
    }

    private var showsPreviewVideo: Bool {
        guard let preview, !model.isSelectedClipUnavailable else { return false }
        switch preview.eligibility {
        case .fullProject, .selectedClipOnly: return true
        case .blocked, .empty: return false
        }
    }

    /// The `구도 조절` tool is shown for an adjustable Clip.
    private var isFramingToolActive: Bool {
        guard let session = model.editSession else { return false }
        return session.tool == .framing && session.canAdjustFraming
    }

    /// The Framing editing presentation (whole source, crop, handles) is on screen: the tool is active and paused.
    private var isFramingPresented: Bool { isFramingToolActive && trimPreview?.isPlaying != true }

    /// ADR-056: the captions over the cropped 9:16 video. Full preview: the committed captions of the Clip actually on
    /// screen (the presentation-timed active Clip, so they change with the video). Edit mode: the caption draft (with
    /// the nested edit), never over the uncropped Framing surface.
    private var captionOverlay: AnyView? {
        if let session = model.editSession {
            // Over the media area even before the first frame is ready; never over the uncropped Framing surface.
            guard !session.isClipUnavailable, trimPreview != nil, !isFramingPresented else { return nil }
            let playing = trimPreview?.isPlaying == true
            let editor = session.captionEditor
            let listMode = session.tool == .captions && editor == nil
            return AnyView(ClipCaptionOverlay(
                captions: session.displayedCaptions,
                // While the opacity slider is dragged the selection box steps aside (no chrome, no drag target).
                editingID: editor?.hidesSelection == true ? nil : editor?.captionID,
                isPlaying: playing,
                openCaption: listMode ? { id in
                    trimPreview?.pause()
                    model.beginEditingCaption(id: id)
                } : nil,
                beginInteraction: {
                    trimPreview?.pause()
                    captionTextFocused = false
                },
                move: editor == nil ? nil : { model.updateCaptionPlacement($0) }
            ))
        }
        guard let preview, !model.isSelectedClipUnavailable else { return nil }
        let captions = model.presentedCaptions(activeClipID: preview.activeClipID ?? model.selectedClipID)
        guard !captions.isEmpty else { return nil }
        return AnyView(ClipCaptionOverlay(captions: captions, isPlaying: true))
    }

    private var showsTrimVideo: Bool {
        guard let trimPreview, let session = model.editSession, !session.isClipUnavailable else { return false }
        return trimPreview.phase != .idle && trimPreview.phase != .failed
    }

    private var selectedPosition: Int? {
        guard let id = model.selectedClipID else { return nil }
        return model.orderedClips.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    private func addClips() {
        guard model.canAddClips else { return }
        Task {
            let added = await model.addClips()
            if added > 0 { AccessibilityNotification.Announcement(L("클립 %lld개를 추가했어요.", added)).post() }
        }
    }

    private func replaceSelectedClip() {
        guard model.canReplaceSelectedClip else { return }
        Task {
            if await model.replaceSelectedClip() != nil {
                AccessibilityNotification.Announcement(L("클립을 교체했어요. 실행 취소할 수 있어요.")).post()
            }
        }
    }

    /// `길이` / `구도` / `자막`: stop first — the selection settles on the Clip whose frame is on screen — then open the
    /// edit mode for it on that tool and release the full preview while it is open.
    private func beginEditing(tool: ClipEditTool) {
        guard model.canBeginEditing else { return }
        preview?.pause()
        guard model.beginEditing() else { return }
        model.selectEditTool(tool)
        preview?.suspend()
    }

    private func beginOrdering() {
        preview?.pause()
        model.beginOrdering()
    }

    private func commitOrdering() {
        let changed = model.orderDraft?.hasChanges ?? false
        Task {
            guard await model.commitOrdering(), changed else { return }
            AccessibilityNotification.Announcement(L("클립 순서를 바꿨어요. 실행 취소할 수 있어요.")).post()
        }
    }

    private func confirmDelete() {
        guard model.canDeleteSelectedClip else { return }
        preview?.pause()
        deleteConfirmationShown = true
    }

    private func deleteSelectedClip() {
        Task {
            guard await model.deleteSelectedClip() else { return }
            AccessibilityNotification.Announcement(L("클립을 삭제했어요. 실행 취소할 수 있어요.")).post()
        }
    }

    // MARK: Stages (ADR-059)

    /// `다음` on `영상 편집`: playback stops cleanly; the Sound draft opens from the committed values.
    private func advanceToSound() {
        preview?.pause()
        model.advanceToSound()
    }

    /// `이전` / `다음` on `소리 편집`: the preview and any audition stop first, then the draft is applied once.
    private func leaveSound(to target: EditorStage) {
        preview?.pause()
        audition.stop()
        Task {
            guard await model.leaveSound(to: target), target == .review else { return }
            enterReview()
        }
    }

    /// `최종 확인` starts at the beginning of the Project; the earlier selection is restored when leaving it.
    private func enterReview() {
        reviewExpanded = false
        selectionBeforeReview = model.selectedClipID
        if let first = model.orderedClips.first?.id { model.select(first) }
        preview?.step(toSeconds: 0)
    }

    private func leaveReview() {
        preview?.pause()
        reviewExpanded = false
        guard model.returnFromReview() else { return }
        if let prior = selectionBeforeReview, model.orderedClips.contains(where: { $0.id == prior }) { model.select(prior) }
        selectionBeforeReview = nil
    }

    private func toggleReviewExpanded() {
        withAnimation(.easeInOut(duration: 0.25)) { reviewExpanded.toggle() }
    }

    /// The picker pauses the preview (so an audition never sounds over it) and resumes it on close if it was playing.
    private func openMusicPicker() {
        resumeAfterPicker = preview?.isPlaying ?? false
        preview?.pause()
        musicPickerShown = true
    }

    private func chooseMusic(_ trackID: String?) {
        audition.stop()
        model.chooseSoundMusic(trackID)
        musicPickerShown = false
    }

    private func musicPickerDismissed() {
        audition.stop()
        if resumeAfterPicker, model.soundSession != nil { preview?.play() }
        resumeAfterPicker = false
    }

    private func loadTrimPreview() {
        guard let trimPreview, let session = model.editSession, !session.isClipUnavailable,
              let clip = model.project.clips.first(where: { $0.id == session.clipID }),
              let end = clip.acceptedEditableEnd, let selection = session.selection else { return }
        // The draft framing is previewed (Trim tool and Framing playback show the intended crop).
        let draft = (try? clip.reframed(session.framing)) ?? clip
        trimPreview.load(clip: draft, orientation: model.project.orientation, editableEnd: end, draft: selection)
    }

    private func cancelEditing() {
        trimPreview?.pause()
        model.cancelEditing()
    }

    private func cancelCaptionEditor() {
        captionTextFocused = false
        model.cancelCaptionEditor()
    }

    private func applyCaptionEditor() {
        guard model.applyCaptionEditor() else {
            AccessibilityNotification.Announcement(L("자막을 입력해 주세요.")).post()
            return
        }
        captionTextFocused = false
    }

    private func commitEditing() {
        trimPreview?.pause()
        let kinds = model.editSession?.changedKinds ?? []
        Task {
            guard await model.commitEditing(), let first = kinds.first else { return }
            let message: String
            if kinds.count > 1 { message = L("클립을 편집했어요. 실행 취소할 수 있어요.") }
            else if first == .trim { message = L("클립 길이를 조절했어요. 실행 취소할 수 있어요.") }
            else if first == .framing { message = L("클립 구도를 조절했어요. 실행 취소할 수 있어요.") }
            else { message = L("클립 자막을 편집했어요. 실행 취소할 수 있어요.") }
            AccessibilityNotification.Announcement(message).post()
        }
    }

    /// `삭제` in the edit mode (no draft): the same Delete as before — no confirmation, Undo restores it.
    private func deleteEditingClip() {
        guard model.canDeleteEditingClip else { return }
        trimPreview?.pause()
        Task {
            guard await model.deleteEditingClip() else { return }
            AccessibilityNotification.Announcement(L("클립을 삭제했어요. 실행 취소할 수 있어요.")).post()
        }
    }

    private func undo() {
        let kind = model.undoTarget
        Task {
            guard await model.undo() else { return }
            AccessibilityNotification.Announcement(L("%@ 실행 취소했어요.", kind?.description ?? L("편집"))).post()
        }
    }

    private func redo() {
        let kind = model.redoTarget
        Task {
            guard await model.redo() else { return }
            AccessibilityNotification.Announcement(L("%@ 다시 실행했어요.", kind?.description ?? L("편집"))).post()
        }
    }
}

/// Identity of the paused Framing frame load: the session, whether the Framing presentation is shown, the playhead.
private struct FramingFrameKey: Equatable {
    let sessionID: UUID?
    let presented: Bool
    let time: CMTime
}

/// Identity of one thumbnail load: the display scale and the active Clips' media and trim ranges
/// (order-independent; a Trim, or its Undo / Redo, re-runs it for the changed Clip).
private struct ThumbnailLoadKey: Hashable {
    let scale: CGFloat
    let sources: Set<ClipThumbnailSource>
}

/// Hosts the system Photos picker for the Editor's production selector (ADR-037 Add, ADR-040
/// Replace): videos only, no library read permission (the picker runs out of process). ONE host
/// serves both flows — the selector's current session sets the selection bound (Add: unlimited,
/// Replace: exactly 1), so two pickers can never compete and a cancel resolves only its own session.
/// Absent under test fakes. Its own selector instance, so the Projects screen's picker host below in
/// the stack never competes.
private struct EditorPhotosPickerHost: ViewModifier {
    let selector: PhotosVideoSelector?

    func body(content: Content) -> some View {
        if let selector {
            @Bindable var selector = selector
            content
                .photosPicker(
                    isPresented: $selector.isPresented,
                    selection: $selector.items,
                    maxSelectionCount: selector.maxSelectionCount,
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

/// Navigation-bar Undo / Redo control: a plain system bar button (symbol only), structurally
/// always present. iOS 26 lays SwiftUI toolbar items out as 36 pt glyph frames inside the 44 pt
/// glass group with the bar's standard touch extension (the accessibility hit-region audit is the
/// authority). Disabled state stays legible (system disabled tint on the dark bar) and is exposed
/// to accessibility together with a hint naming the edit it targets.
private struct EditorHistoryButton: View {
    let symbol: String
    let label: String
    let identifier: String
    let hint: String?
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(label, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
    }
}

/// Full flexible Preview canvas: owns every point between the navigation bar and the transport row
/// and is the same black as the workspace — no card, no visible boundary. The Project composition
/// aspect-fits (9:16) inside the media area through an `AVPlayerLayer` (ADR-052); the faint glyph stays
/// beneath it until the first frame is drawn. Future Text / Sticker tools overlay the canvas through the
/// `ZStack` without taking layout space. The selected clip is described for accessibility.
///
/// STEP 13 (ADR-040): when the SELECTED Clip's media is structurally unavailable, the same canvas
/// hosts a centred neutral shell (`video.slash`, title, message, `클립 교체`) as an overlay layer —
/// no red card, no alert, no second Delete (the dock trash stays the one destructive control).
struct ProjectPreviewCanvas: View {
    let orientation: ProjectOrientation
    let selectedClip: VlogClip?
    let selectedPosition: Int?
    var isSelectedClipUnavailable = false
    var canReplace = false
    var isReplacing = false
    var replace: () -> Void = {}
    /// The edit mode hides `클립 교체` (only `삭제` is offered there).
    var showsReplace = true
    var player: AVPlayer? = nil
    var showsVideo = false
    /// Phase 7 Framing: the crop editor over the whole canvas area (the source may be wider than 9:16).
    var framingEditor: AnyView? = nil
    /// Phase 7 Simple Clip Text (ADR-056): captions drawn over the final 9:16 media area, above the video.
    var captionOverlay: AnyView? = nil

    private var mediaAspect: CGFloat {
        switch orientation {
        case .portrait9x16: return 9.0 / 16.0
        case .landscape16x9: return 16.0 / 9.0
        }
    }

    var body: some View {
        ZStack {
            // The canvas itself stays ONE accessibility element with a stable identity whatever is
            // selected; the unavailable shell is a sibling layer with its own readable elements.
            ZStack {
                EditorWorkspace.canvas
                // Media area: where the Project's 9:16 content will aspect-fit later. Invisible now.
                Color.clear
                    .aspectRatio(mediaAspect, contentMode: .fit)
                    .overlay {
                        Image(systemName: "film")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(Color(white: 0.28))
                            .opacity(isSelectedClipUnavailable ? 0 : 1)
                    }
                    .overlay {
                        if let player, showsVideo {
                            PreviewPlayerLayerView(player: player)
                        }
                    }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("projectEditorPreview")
            .accessibilityLabel(accessibilityText)
            if let framingEditor {
                framingEditor
            }
            if let captionOverlay {
                // The same 9:16 media area as the video (the composition fills it exactly), above it.
                Color.clear
                    .aspectRatio(mediaAspect, contentMode: .fit)
                    .overlay { captionOverlay }
            }
            if isSelectedClipUnavailable {
                UnavailableClipShell(canReplace: canReplace, isReplacing: isReplacing, showsReplace: showsReplace, replace: replace)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 4)
    }

    private var accessibilityText: String {
        guard let selectedPosition else { return L("Preview, no clip selected") }
        return L("Preview, selected clip %lld", selectedPosition) + (isSelectedClipUnavailable ? L(", unavailable") : "")
    }
}

/// Centred neutral unavailable shell (DESIGN §19 STEP 13): glyph, exact V1 copy and the one Replace
/// action. Workspace-consistent (dark control surface, light foreground), no destructive colour, no
/// second Delete. The button keeps a 44 pt target and shows progress while the Replace transaction
/// runs; it is disabled (never hidden) while any other mutation is in flight.
private struct UnavailableClipShell: View {
    let canReplace: Bool
    let isReplacing: Bool
    var showsReplace = true
    let replace: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "video.slash")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(EditorWorkspace.secondaryText)
                .accessibilityHidden(true)
            Text(L("클립을 사용할 수 없어요"))
                .font(.headline)
                .foregroundStyle(EditorWorkspace.primaryText)
                .accessibilityIdentifier("unavailableClipTitle")
            Text(L("파일을 찾을 수 없어요."))
                .font(.subheadline)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .accessibilityIdentifier("unavailableClipMessage")
            if showsReplace {
            Button(action: replace) {
                ZStack {
                    Text(L("클립 교체"))
                        .font(.body.weight(.medium))
                        .foregroundStyle(canReplace ? EditorWorkspace.primaryText : EditorWorkspace.secondaryText)
                        .opacity(isReplacing ? 0 : 1)
                    if isReplacing {
                        ProgressView().controlSize(.small).tint(EditorWorkspace.secondaryText)
                    }
                }
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .background(EditorWorkspace.control, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canReplace)
            .padding(.top, 6)
            .accessibilityIdentifier("replaceSelectedClip")
            .accessibilityLabel(L("클립 교체"))
            .accessibilityHint(L("사진 보관함에서 이 클립을 교체합니다."))
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("unavailableClipShell")
    }
}

/// Minimal recoverable state when the requested Project no longer exists. Never invents a
/// replacement Project.
struct ProjectEditorUnavailableView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text(L("Project unavailable")).font(.headline)
            Text(L("This project is no longer available."))
                .font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .accessibilityIdentifier("projectEditorUnavailable")
    }
}

/// Applies the export presentation when the Editor has an export flow.
private struct OptionalExportPresentation: ViewModifier {
    let flow: ExportFlowModel?
    let leave: () -> Void

    func body(content: Content) -> some View {
        if let flow {
            content.modifier(ExportFlowPresentation(flow: flow, leave: leave))
        } else {
            content
        }
    }
}

/// Back to Projects while an unsaved export exists (the system Back cannot ask first).
private struct EditorLeaveButton: View {
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(isEnabled ? EditorWorkspace.primaryText : EditorWorkspace.disabledText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier("editorLeave")
        .accessibilityLabel(L(ExportCopy.leave))
        .accessibilityHint(L(ExportCopy.leaveHint))
    }
}
