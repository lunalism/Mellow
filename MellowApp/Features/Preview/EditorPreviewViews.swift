import AVFoundation
import SwiftUI
import UIKit

/// The preview video surface: an `AVPlayerLayer` aspect-fitting the 9:16 composition into the canvas
/// media area. Transparent until the first frame is drawn, so the placeholder glyph below stays visible
/// while a composition is prepared.
struct PreviewPlayerLayerView: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> PlayerLayerUIView {
        let view = PlayerLayerUIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: PlayerLayerUIView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }

    static func dismantleUIView(_ view: PlayerLayerUIView, coordinator: ()) {
        view.playerLayer.player = nil
    }

    final class PlayerLayerUIView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        // swiftlint:disable:next force_cast
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

/// ADR-052 transport row between the canvas and the timeline dock: play / pause (44 pt), a whole-project
/// scrubber, and `current / total`. A short notice sits above the row when the Full Vlog Preview is
/// blocked by an unavailable Clip or the preview could not play.
struct PreviewTransportBar: View {
    let controller: EditorPreviewController

    var body: some View {
        VStack(spacing: 2) {
            if let notice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .multilineTextAlignment(.center)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("previewNotice")
            }
            HStack(spacing: 6) {
                Button(action: controller.togglePlayback) {
                    Image(systemName: showsPause ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(controller.canTogglePlayback ? EditorWorkspace.primaryText : EditorWorkspace.hairline)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!controller.canTogglePlayback)
                .accessibilityIdentifier("previewPlayPause")
                .accessibilityLabel(showsPause ? L("일시정지") : L("재생"))

                Slider(
                    value: Binding(get: { controller.currentSeconds }, set: { controller.scrubOrStep(toSeconds: $0) }),
                    in: 0...max(controller.durationSeconds, 0.001),
                    onEditingChanged: { editing in
                        if editing { controller.beginScrub() } else { controller.endScrub() }
                    }
                )
                .tint(EditorWorkspace.primaryText)
                .disabled(!controller.canScrub)
                .accessibilityIdentifier("previewScrubber")
                .accessibilityLabel(L("재생 위치"))
                .accessibilityValue(timeText)

                Text(timeText)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .fixedSize()
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("previewTime")
            }
            .frame(height: 44)
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("previewTransport")
    }

    private var showsPause: Bool { controller.isPlaying }

    private var timeText: String {
        L("%@ / %@", PreviewTimeText.string(seconds: controller.currentSeconds), PreviewTimeText.string(seconds: controller.durationSeconds))
    }

    private var notice: String? {
        if controller.phase == .failed { return L("미리보기를 재생할 수 없어요.") }
        if controller.eligibility.isFullPreviewBlocked { return L("사용할 수 없는 클립이 있어 전체 재생은 할 수 없어요.") }
        return nil
    }
}

/// Preview position text in the app's one duration format (`12.3s` / `12.3초`).
enum PreviewTimeText {
    static func string(seconds: Double) -> String {
        L("%.1fs", seconds.isFinite ? max(0, seconds) : 0)
    }
}

extension EditorPreviewController {
    /// Slider value changes: a drag between `beginScrub` / `endScrub` scrubs live; a discrete change (VoiceOver
    /// increment / decrement) is one exact seek.
    func scrubOrStep(toSeconds seconds: Double) {
        if isScrubbing {
            scrub(toSeconds: seconds)
        } else if abs(seconds - currentSeconds) > 0.0005 {
            // A value equal to the shown position (e.g. the slider echoing its last drag value after release)
            // is no new request.
            beginScrub()
            scrub(toSeconds: seconds)
            endScrub()
        }
    }
}
