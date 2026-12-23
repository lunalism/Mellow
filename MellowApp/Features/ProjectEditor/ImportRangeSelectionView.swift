import AVFoundation
import SwiftUI

/// ADR-058 range step (owner-approved prototype `Mellow-Range`): `취소` / `구간 선택` (`긴 영상 k / n` or `원본 m:ss.s`) /
/// `다음` · `완료`; the whole source uncropped with play / pause; the range text and `선택 x.x초`; a local filmstrip
/// (43 pt per second, centred on the range) with two orange handles, a dimmed outside and the playhead; the
/// whole-source overview (orange range, white knob, `0:00` · `원본 전체` · total); and `‹ 이전` ·
/// `1초에서 5초까지 선택` · `건너뛰기`.
///
/// Swiping the filmstrip moves the range (length kept); a handle resizes it; the overview centres it where it is
/// touched. Every change pauses and shows the moved boundary. Play runs the range with the source's own audio and
/// stops at its end. Leaving the screen or the foreground stops audio.
struct ImportRangeSelectionView: View {
    let session: ImportRangeSelectionSession
    @State private var preview = RangePreviewController()
    @State private var thumbnails = RangeThumbnailStore()
    /// Filmstrip centre (source seconds); follows the range except while a handle is dragged.
    @State private var camera: Double = 2.5
    @State private var drag: FilmstripDrag?
    /// The overview bar is being dragged (thumbnail work waits, the preview gets the decoder).
    @State private var isScrubbingOverview = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.mellowAccessibilityTextSize) private var accessibilityTextSize

    static let pointsPerSecond: Double = 43
    static var slotsPerSecond: Double { RangeThumbnailStore.slotsPerSecond }

    private struct FilmstripDrag {
        enum Action { case film, start, end }
        let action: Action
        let start: Double
        let end: Double
        let x: Double
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                previewArea
                panel
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
            }
            .background(Color(white: 0.02).ignoresSafeArea())
            .toolbar { toolbar }
            .toolbarBackground(Color(white: 0.02), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled()
        .onAppear(perform: loadCurrent)
        .onChange(of: session.index) { _, _ in loadCurrent() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { preview.pause() } }
        .onChange(of: thumbnailActivity, initial: true) { _, activity in thumbnails.setActivity(activity) }
        .onDisappear {
            // Only this view's player and filmstrip are released. The view may be torn down and rebuilt while the
            // range step stays presented (the Photos picker's closing animation can recreate the cover's content), so
            // disappearing is not `취소`: the session ends only through its own buttons, the cover's dismissal
            // (`ImportRangeSelectionCover`) or the originating route going away (the presenting model).
            preview.suspend()
            thumbnails.reset()
        }
    }

    // MARK: Bars

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: cancel) {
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
            .accessibilityIdentifier("rangeCancel")
            .accessibilityLabel(L("구간 선택 취소"))
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 1) {
                Text(L("구간 선택"))
                    .mellowFont(.stageHeading)
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("rangeTitle")
                Text(subtitle)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .accessibilityIdentifier("rangeProgress")
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: confirm) {
                Text(session.isLast ? L("완료") : L("다음"))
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
            .accessibilityIdentifier("rangeConfirm")
        }
    }

    private var subtitle: String {
        session.count > 1
            ? L("긴 영상 %lld / %lld", session.index + 1, session.count)
            : L("원본 %@", Self.stamp(session.sourceSeconds))
    }

    // MARK: Preview

    private var previewArea: some View {
        ZStack {
            Color.black
            PreviewPlayerLayerView(player: preview.engine.player)
            if preview.didFail {
                Text(L("영상을 재생할 수 없어요"))
                    .font(.subheadline)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { preview.togglePlayback() }
        .accessibilityElement()
        .accessibilityLabel(L("미리보기"))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(preview.isPlaying ? L("일시정지") : L("재생"))
        .accessibilityAction { preview.togglePlayback() }
        .accessibilityIdentifier("rangePreview")
    }

    // MARK: Panel

    private var panel: some View {
        VStack(spacing: 0) {
            transportRow
                .padding(.horizontal, 8)
            filmstrip
                .frame(height: 70)
                .padding(.top, 6)
            overview
                .padding(.top, 2)
                .padding(.horizontal, 7)
            bottomRow
                .padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(white: 0.118), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
    }

    private var transportRow: some View {
        HStack(spacing: 10) {
            Button { preview.togglePlayback() } label: {
                Image(systemName: preview.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .accessibilityLabel(preview.isPlaying ? L("일시정지") : L("재생"))
            .accessibilityIdentifier("rangePlay")
            Text(L("%@ – %@", Self.stamp(session.draft.start), Self.stamp(session.draft.end)))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(EditorWorkspace.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(accessibilityTextSize ? 0.5 : 0.75)
                .accessibilityIdentifier("rangeTimes")
            Spacer(minLength: 6)
            if accessibilityTextSize {
                // ADR-063 A6: at accessibility sizes the length keeps priority but may shrink, so it can never push the
                // panel (and its Back / Skip buttons) past the screen edges.
                Text(L("선택 %.1f초", session.draft.duration))
                    .font(.body.weight(.bold).monospacedDigit())
                    .foregroundStyle(MellowDesignSystem.signatureOrange400)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .layoutPriority(1)
                    .accessibilityIdentifier("rangeLength")
            } else {
                Text(L("선택 %.1f초", session.draft.duration))
                    .font(.body.weight(.bold).monospacedDigit())
                    .foregroundStyle(MellowDesignSystem.signatureOrange400)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityIdentifier("rangeLength")
            }
        }
    }

    private var overviewTimes: some View {
        HStack {
            Text("0:00")
                .accessibilityHidden(true)
            Spacer()
            Text(Self.stamp(session.sourceSeconds))
                .accessibilityLabel(L("원본 길이"))
                .accessibilityValue(Self.stamp(session.sourceSeconds))
                .accessibilityIdentifier("rangeSourceLength")
        }
        .foregroundStyle(Color(white: 0.67))
    }

    private var rangeHint: some View {
        Text(L("1초에서 5초까지 선택"))
            .font(.caption)
            .foregroundStyle(EditorWorkspace.secondaryText)
    }

    @ViewBuilder private var bottomRow: some View {
        if accessibilityTextSize {
            // ADR-063 A6: at accessibility sizes the hint gets its own line above the buttons instead of sharing (and
            // being covered by) their row.
            VStack(spacing: 4) {
                rangeHint
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("rangeHint")
                bottomButtons
                    .frame(minHeight: 44)
            }
        } else {
            ZStack {
                rangeHint
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 90)
                    .accessibilityIdentifier("rangeHint")
                bottomButtons
            }
            .frame(minHeight: 44)
        }
    }

    private var bottomButtons: some View {
        HStack {
            if session.canGoBack {
                Button(action: goBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").font(.footnote.weight(.semibold))
                        Text(L("이전")).font(.footnote)
                    }
                    .foregroundStyle(EditorWorkspace.primaryText)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .accessibilityLabel(L("이전 영상"))
                .accessibilityIdentifier("rangeBack")
            }
            Spacer()
            if session.allowsSkip {
                Button(action: skip) {
                    Text(L("건너뛰기"))
                        .font(.footnote)
                        .foregroundStyle(EditorWorkspace.secondaryText)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .accessibilityHint(L("이 영상을 가져오지 않아요."))
                .accessibilityIdentifier("rangeSkip")
            }
        }
    }

    // MARK: Filmstrip

    private var filmstrip: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let draft = session.draft
            let left = x(draft.start, width), right = x(draft.end, width)
            ZStack(alignment: .topLeading) {
                thumbnailRow(width: width)
                    .onChange(of: thumbnailDemand(width: width), initial: true) { _, demand in thumbnails.update(demand) }
                    .frame(width: width, height: 62)
                    .background(Color(white: 0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .padding(.top, 4)
                // Dimmed outside of the range.
                Color.black.opacity(0.65)
                    .frame(width: max(0, min(width, left)), height: 66)
                    .padding(.top, 2)
                Color.black.opacity(0.65)
                    .frame(width: max(0, width - max(0, right)), height: 66)
                    .offset(x: max(0, right))
                    .padding(.top, 2)
                // Range frame and handles (outside the range edges).
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(MellowDesignSystem.signatureOrange400, lineWidth: 3)
                    .frame(width: max(0, right - left + 28), height: 66)
                    .offset(x: left - 14)
                    .padding(.top, 2)
                handle.offset(x: left - 14).padding(.top, 2)
                handle.offset(x: right).padding(.top, 2)
                // Playhead.
                Capsule()
                    .fill(EditorWorkspace.primaryText)
                    .frame(width: 2.5, height: 70)
                    .shadow(color: .black.opacity(0.4), radius: 1.5)
                    .offset(x: x(min(max(preview.isPlaying ? preview.time : draft.playhead, draft.start), draft.end), width) - 1.25)
                    .accessibilityHidden(true)
            }
            .frame(width: width, height: 70, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(filmstripGesture(width: width))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("선택 구간"))
            .accessibilityValue(rangeAccessibilityValue)
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? 0.5 : -0.5
                session.shift(toStart: session.draft.start + step)
                followRange(animated: false)
                showDraft()
            }
            .accessibilityIdentifier("rangeFilmstrip")
            .overlay(alignment: .topLeading) { handleAccessibility(width: width, left: left, right: right) }
            .overlay(alignment: .bottomTrailing) { filmstripDiagnostics }
        }
    }

    private var handle: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(MellowDesignSystem.signatureOrange400)
            .frame(width: 14, height: 66)
            .overlay(Capsule().fill(Color(red: 0.33, green: 0.14, blue: 0.08)).frame(width: 2.6, height: 16))
            .accessibilityHidden(true)
    }

    /// Two adjustable elements on the handles (start / end, ±0.1 s), for assistive technologies and UI tests.
    private func handleAccessibility(width: Double, left: Double, right: Double) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: 30, height: 70)
                .contentShape(Rectangle())
                .offset(x: left - 22)
                .accessibilityElement()
                .accessibilityLabel(L("구간 시작"))
                .accessibilityValue(Self.stamp(session.draft.start))
                .accessibilityAdjustableAction { direction in
                    session.stretch(.start, to: session.draft.start + (direction == .increment ? 0.1 : -0.1))
                    showDraft()
                }
                .accessibilityIdentifier("rangeStartHandle")
            Color.clear
                .frame(width: 30, height: 70)
                .contentShape(Rectangle())
                .offset(x: right - 8)
                .accessibilityElement()
                .accessibilityLabel(L("구간 끝"))
                .accessibilityValue(Self.stamp(session.draft.end))
                .accessibilityAdjustableAction { direction in
                    session.stretch(.end, to: session.draft.end + (direction == .increment ? 0.1 : -0.1))
                    showDraft()
                }
                .accessibilityIdentifier("rangeEndHandle")
        }
        .allowsHitTesting(false)
    }

    /// The slots the filmstrip draws at the current camera (one extra on each side).
    private func visibleSlots(width: Double) -> ClosedRange<Int> {
        let slotWidth = Self.pointsPerSecond / Self.slotsPerSecond
        let first = Int(((camera - width / 2 / Self.pointsPerSecond) * Self.slotsPerSecond).rounded(.down))
        let count = Int((width / slotWidth).rounded(.up)) + 2
        return first...(first + count - 1)
    }

    /// What the filmstrip shows: the source it belongs to travels with the slots, so a request never runs against
    /// another source (owner iPhone 12 report 2026-12-18).
    private func thumbnailDemand(width: Double) -> RangeThumbnailStore.Demand {
        RangeThumbnailStore.Demand(source: session.current.candidate.id, url: session.current.candidate.url,
                                   duration: session.sourceSeconds, visibleSlots: visibleSlots(width: width),
                                   selected: session.draft.start...session.draft.end)
    }

    private var thumbnailActivity: RangeThumbnailStore.Activity {
        drag != nil || isScrubbingOverview ? .interacting : preview.isPlaying ? .playing : .idle
    }

    private func thumbnailRow(width: Double) -> some View {
        let slotWidth = Self.pointsPerSecond / Self.slotsPerSecond
        let duration = session.sourceSeconds
        let source = session.current.candidate.id
        return ZStack(alignment: .topLeading) {
            ForEach(visibleSlots(width: width), id: \.self) { slot in
                let t = Double(slot) / Self.slotsPerSecond
                if t >= 0, t < duration {
                    thumbnail(RangeThumbnailKey(source: source, slot: slot))
                        .frame(width: min(slotWidth + 0.3, (duration - t) * Self.pointsPerSecond), height: 62)
                        .clipped()
                        .offset(x: x(t, width))
                }
            }
        }
        .frame(width: width, height: 62, alignment: .topLeading)
    }

    /// A cell shows its own source's frame or the neutral placeholder (a failed cell is retried; never another
    /// source's image).
    private func thumbnail(_ key: RangeThumbnailKey) -> some View {
        ZStack {
            Color(white: 0.1)
            if let image = thumbnails.image(key) {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            }
        }
    }

    /// UI tests only (DEBUG + `-uiTestCamera`): how many visible cells show a real frame.
    @ViewBuilder private var filmstripDiagnostics: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestCamera") {
            let progress = thumbnails.visibleProgress
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel("filmstrip \(session.index + 1) loaded \(progress.loaded) of \(progress.visible) failed \(progress.failed)")
                .accessibilityIdentifier("rangeFilmstripDiagnostics")
        }
        #endif
    }

    private func x(_ time: Double, _ width: Double) -> Double { width / 2 + Self.pointsPerSecond * (time - camera) }

    private func filmstripGesture(width: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let draft = session.draft
                if drag == nil {
                    let left = x(draft.start, width), right = x(draft.end, width), startX = value.startLocation.x
                    let action: FilmstripDrag.Action = startX > left - 27 && startX < left + 13 ? .start
                        : startX > right - 13 && startX < right + 27 ? .end : .film
                    drag = FilmstripDrag(action: action, start: draft.start, end: draft.end, x: startX)
                    preview.pause()
                }
                guard let drag else { return }
                let moved = value.location.x - drag.x
                switch drag.action {
                case .film:
                    session.shift(toStart: drag.start - moved / Self.pointsPerSecond)
                    followRange(animated: false)
                case .start:
                    session.stretch(.start, to: drag.start + moved / Self.pointsPerSecond)
                case .end:
                    session.stretch(.end, to: drag.end + moved / Self.pointsPerSecond)
                }
                showDraft(precision: .interactive)
            }
            .onEnded { _ in
                RangePerfTrace.record("release")
                drag = nil
                followRange(animated: true)
                preview.settle()
            }
    }

    // MARK: Overview

    private var overview: some View {
        VStack(spacing: 8) {
            GeometryReader { geometry in
                let width = geometry.size.width, duration = max(session.sourceSeconds, 0.001)
                let a = width * session.draft.start / duration, b = width * session.draft.end / duration
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.32)).frame(height: 4)
                    Capsule().fill(MellowDesignSystem.signatureOrange400).frame(width: max(3, b - a), height: 6).offset(x: a)
                    Circle().fill(EditorWorkspace.primaryText).frame(width: 14, height: 14).offset(x: (a + b) / 2 - 7)
                }
                .frame(height: 44)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    if drag == nil { preview.pause() }
                    isScrubbingOverview = true
                    session.center(at: duration * min(max(value.location.x / max(width, 1), 0), 1))
                    followRange(animated: false)
                    showDraft(precision: .interactive)
                }.onEnded { _ in
                    RangePerfTrace.record("release")
                    isScrubbingOverview = false
                    preview.settle()
                })
                .accessibilityElement()
                .accessibilityLabel(L("원본 전체 위치"))
                .accessibilityValue(rangeAccessibilityValue)
                .accessibilityAdjustableAction { direction in
                    let step = max(1, session.sourceSeconds / 20) * (direction == .increment ? 1 : -1)
                    session.shift(toStart: session.draft.start + step)
                    followRange(animated: false)
                    showDraft()
                }
                .accessibilityIdentifier("rangeOverview")
            }
            .frame(height: 44)
            if accessibilityTextSize {
                // ADR-063 A6: at accessibility sizes the label sits on its own line above the two times instead of
                // overlapping them.
                VStack(spacing: 2) {
                    Text(L("원본 전체")).foregroundStyle(EditorWorkspace.secondaryText)
                        .minimumScaleFactor(0.5)
                    overviewTimes
                }
                .font(.caption2.monospacedDigit())
                .lineLimit(1)
            } else {
                ZStack {
                    Text(L("원본 전체")).foregroundStyle(EditorWorkspace.secondaryText)
                    overviewTimes
                }
                .font(.caption2.monospacedDigit())
                .lineLimit(1)
            }
        }
    }

    private var rangeAccessibilityValue: String {
        L("%@부터 %@까지, %.1f초", Self.stamp(session.draft.start), Self.stamp(session.draft.end), session.draft.duration)
    }

    // MARK: Actions

    private func loadCurrent() {
        let draft = session.draft
        camera = (draft.start + draft.end) / 2
        drag = nil
        RangePerfTrace.record("source", ["index": session.index, "count": session.count, "seconds": session.sourceSeconds,
                                         "start": draft.start, "end": draft.end])
        preview.onTime = { [session] seconds in session.setPlayhead(seconds) }
        preview.load(session.current.candidate.url, range: draft.start...draft.end, playhead: draft.playhead)
    }

    private func showDraft(precision: RangePreviewController.Precision = .exact) {
        let draft = session.draft
        preview.show(range: draft.start...draft.end, playhead: draft.playhead, precision: precision)
    }

    private func followRange(animated: Bool) {
        let middle = (session.draft.start + session.draft.end) / 2
        if animated, !UIAccessibility.isReduceMotionEnabled {
            withAnimation(.easeOut(duration: 0.22)) { camera = middle }
        } else {
            camera = middle
        }
    }

    private func confirm() {
        preview.pause()
        session.confirmCurrent()
    }

    private func skip() {
        preview.pause()
        session.skipCurrent()
    }

    private func goBack() {
        preview.pause()
        session.goBack()
    }

    private func cancel() {
        preview.suspend()
        session.cancel()
    }

    /// `m:ss.s` (tenths, truncated like the prototype's stamp).
    static func stamp(_ seconds: Double) -> String {
        let tenths = Int((max(0, seconds) * 10).rounded())
        return String(format: "%d:%02d.%d", tenths / 600, (tenths / 10) % 60, tenths % 10)
    }
}

/// Presents the range step full screen while an import operation has one.
struct ImportRangeSelectionCover: ViewModifier {
    let session: ImportRangeSelectionSession?
    let dismissed: () -> Void

    func body(content: Content) -> some View {
        content.fullScreenCover(item: Binding(get: { session }, set: { if $0 == nil { dismissed() } })) { session in
            ImportRangeSelectionView(session: session)
        }
    }
}
