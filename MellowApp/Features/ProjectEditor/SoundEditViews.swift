import AVFoundation
import SwiftUI

/// `소리` in the dock (ADR-057): opens the Sound screen for the whole Project. Same 44 pt glyph-and-caption style as
/// `편집`, beside it.
struct SoundButton: View {
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Image(systemName: "slider.vertical.3").font(.system(size: 17, weight: .medium))
                Text(L("소리")).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(isEnabled ? MellowDesignSystem.signatureOrange500 : EditorWorkspace.disabledText)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityIdentifier("openSound")
        .accessibilityLabel(L("소리"))
        .accessibilityHint(L("클립의 원본 소리와 배경음악을 조절해요."))
    }
}

/// Previous / next Clip beside the Sound screen's canvas (46 pt circles, 44 pt+ targets).
struct SoundClipNavigation: View {
    let model: ProjectEditorModel

    var body: some View {
        HStack {
            arrow(symbol: "chevron.left", label: L("이전 클립"), identifier: "soundPreviousClip", target: neighbour(-1))
            Spacer()
            arrow(symbol: "chevron.right", label: L("다음 클립"), identifier: "soundNextClip", target: neighbour(1))
        }
        .padding(.horizontal, 12)
    }

    private func neighbour(_ offset: Int) -> UUID? {
        let clips = model.orderedClips
        guard let id = model.selectedClipID, let index = clips.firstIndex(where: { $0.id == id }),
              clips.indices.contains(index + offset) else { return nil }
        return clips[index + offset].id
    }

    private func arrow(symbol: String, label: String, identifier: String, target: UUID?) -> some View {
        Button {
            if let target { model.select(target) }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(target == nil ? EditorWorkspace.disabledText : EditorWorkspace.primaryText)
                .frame(width: 46, height: 46)
                .background(Color(white: 0.106), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(target == nil)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}

/// The Sound screen below the canvas (ADR-057 unified Sound screen): transport with the repeat toggle, the two volume
/// lines (`원본 소리` for the current Clip, `배경음악` for the whole video) both visible, and the music row that opens the
/// picker. Every change is a draft the preview plays live; only `적용` saves.
struct SoundEditPanel: View {
    let model: ProjectEditorModel
    let session: SoundEditSession
    let preview: EditorPreviewController?
    let openPicker: () -> Void
    /// The Clip an original-sound drag began on: the adjustment stays bound to it even when playback moves on.
    @State private var dragClipID: UUID?

    var body: some View {
        VStack(spacing: 8) {
            if let preview { SoundTransportRow(model: model, session: session, preview: preview) }
            VStack(spacing: 0) {
                originalLine
                Divider().overlay(Color(white: 0.19))
                musicLine
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .background(Color(white: 0.075), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            SoundMusicRow(session: session, isUnavailable: preview?.isMusicUnavailable == true && session.musicTrackID != nil, action: openPicker)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(EditorWorkspace.dock, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("soundPanel")
    }

    // MARK: Original sound (current Clip)

    private var boundClipID: UUID? { dragClipID ?? model.selectedClipID }

    private var boundPosition: Int {
        guard let id = boundClipID else { return 0 }
        return (model.orderedClips.firstIndex { $0.id == id } ?? -1) + 1
    }

    private var hasNoAudio: Bool {
        guard let id = boundClipID, let preview else { return false }
        return preview.clipsWithoutAudio.contains(id)
    }

    private var originalLine: some View {
        let volume = boundClipID.map(session.volume(of:)) ?? AudioVolume.originalDefault
        let enabled = boundClipID != nil && !hasNoAudio
        return VStack(alignment: .leading, spacing: 0) {
            SoundLineLabel(title: L("원본 소리"), scope: hasNoAudio ? L("클립 %lld · 소리 없음", boundPosition) : L("클립 %lld", boundPosition),
                           value: enabled ? "\(volume)%" : "—", isEnabled: enabled,
                           scopeIdentifier: "soundOriginalScope", valueIdentifier: "soundOriginalValue")
            HStack(spacing: 6) {
                SoundMuteButton(isMuted: volume == 0, isEnabled: enabled,
                                label: volume == 0 ? L("원본 소리 음소거 해제") : L("원본 소리 음소거"), identifier: "soundOriginalMute") {
                    if let id = boundClipID { model.toggleSoundClipMute(id) }
                }
                Slider(
                    value: Binding(get: { Double(volume) }, set: { value in
                        if let id = boundClipID { model.setSoundClipVolume(AudioVolume.clamped(value), for: id) }
                    }),
                    in: 0...100, step: 1,
                    onEditingChanged: { editing in dragClipID = editing ? model.selectedClipID : nil }
                )
                .tint(MellowDesignSystem.signatureOrange400)
                .disabled(!enabled)
                .accessibilityIdentifier("soundOriginalSlider")
                .accessibilityLabel(L("클립 %lld 원본 소리", boundPosition))
                .accessibilityValue("\(volume)%")
                .accessibilityAdjustableAction { direction in
                    guard let id = boundClipID else { return }
                    model.setSoundClipVolume(SoundVolumeStep.stepped(volume, up: direction == .increment), for: id)
                }
            }
            .frame(minHeight: 44)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    // MARK: Background music (whole video)

    private var musicLine: some View {
        let chosen = session.musicTrackID != nil
        let volume = session.musicVolume
        return VStack(alignment: .leading, spacing: 0) {
            SoundLineLabel(title: L("배경음악"), scope: L("전체 영상"), value: chosen ? "\(volume)%" : "—", isEnabled: chosen,
                           scopeIdentifier: "soundMusicScope", valueIdentifier: "soundMusicValue")
            HStack(spacing: 6) {
                SoundMuteButton(isMuted: chosen && volume == 0, isEnabled: chosen,
                                label: chosen && volume == 0 ? L("배경음악 음소거 해제") : L("배경음악 음소거"), identifier: "soundMusicMute") {
                    model.toggleSoundMusicMute()
                }
                Slider(
                    value: Binding(get: { Double(chosen ? volume : 0) }, set: { model.setSoundMusicVolume(AudioVolume.clamped($0)) }),
                    in: 0...100, step: 1
                )
                .tint(MellowDesignSystem.signatureOrange400)
                .disabled(!chosen)
                .accessibilityIdentifier("soundMusicSlider")
                .accessibilityLabel(L("전체 영상 배경음악"))
                .accessibilityValue(chosen ? "\(volume)%" : L("음악 없음"))
                .accessibilityAdjustableAction { direction in
                    model.setSoundMusicVolume(SoundVolumeStep.stepped(volume, up: direction == .increment))
                }
            }
            .frame(minHeight: 44)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

/// Assistive (VoiceOver) adjustment of a volume: the next whole 10 % up or down, clamped to 0–100 %. The slider
/// itself allows every 1 %.
enum SoundVolumeStep {
    static func stepped(_ value: Int, up: Bool) -> Int {
        let next = up ? (value / 10 + 1) * 10 : ((value + 9) / 10 - 1) * 10
        return min(max(next, 0), 100)
    }
}

private struct SoundLineLabel: View {
    let title: String
    let scope: String
    let value: String
    /// Off (no music / no audio track): the title steps down to the secondary ink and the value to `—`; every text
    /// keeps readable contrast (only the controls are dimmed by being disabled).
    let isEnabled: Bool
    let scopeIdentifier: String
    let valueIdentifier: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isEnabled ? EditorWorkspace.primaryText : EditorWorkspace.secondaryText)
                .lineLimit(1)
            Text(scope)
                .font(.caption)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .lineLimit(1)
                .accessibilityIdentifier(scopeIdentifier)
            Spacer(minLength: 4)
            Group {
                if isEnabled {
                    Text(verbatim: value)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(MellowDesignSystem.signatureOrange400)
                } else {
                    // `—` (off) drawn as a short bar: the slider below speaks the state (`음악 없음`).
                    Capsule()
                        .fill(EditorWorkspace.secondaryText)
                        .frame(width: 12, height: 2)
                        .padding(.vertical, 8)
                }
            }
            .frame(minWidth: 44, alignment: .trailing)
            .accessibilityIdentifier(valueIdentifier)
        }
        .padding(.leading, 8)
        // The slider below reads the name, scope and value; this row is its visible caption only.
        .accessibilityHidden(true)
    }
}

private struct SoundMuteButton: View {
    let isMuted: Bool
    let isEnabled: Bool
    let label: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(isMuted ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.primaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}

/// Play / pause, the scrubber and clock (over the repeated Clip while repeating, over the Project otherwise) and the
/// `현재 클립 반복` toggle.
private struct SoundTransportRow: View {
    let model: ProjectEditorModel
    let session: SoundEditSession
    let preview: EditorPreviewController

    private var span: (start: Double, duration: Double)? {
        guard session.repeatsCurrentClip, let id = preview.loopClipID, let span = preview.span(of: id) else { return nil }
        return (span.start.seconds, span.duration.seconds)
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: preview.togglePlayback) {
                Image(systemName: preview.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(preview.canTogglePlayback ? EditorWorkspace.primaryText : EditorWorkspace.hairline)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!preview.canTogglePlayback)
            .accessibilityIdentifier("soundPlayPause")
            .accessibilityLabel(preview.isPlaying ? L("일시정지") : L("재생"))

            let start = span?.start ?? 0
            let length = span?.duration ?? preview.durationSeconds
            Slider(
                value: Binding(get: { min(max(preview.currentSeconds - start, 0), length) },
                               set: { preview.scrubOrStep(toSeconds: start + $0) }),
                in: 0...max(length, 0.001),
                onEditingChanged: { editing in
                    if editing { preview.beginScrub() } else { preview.endScrub() }
                }
            )
            .tint(EditorWorkspace.primaryText)
            .disabled(!preview.canScrub)
            .accessibilityIdentifier("soundScrubber")
            .accessibilityLabel(L("재생 위치"))
            .accessibilityValue(timeText(start: start, length: length))

            Text(timeText(start: start, length: length))
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(EditorWorkspace.secondaryText)
                .lineLimit(1)
                .fixedSize()
                .accessibilityHidden(true)
                .accessibilityIdentifier("soundTime")

            Button {
                model.setSoundRepeats(!session.repeatsCurrentClip)
                AccessibilityNotification.Announcement(session.repeatsCurrentClip
                    ? L("다음 클립으로 이어서 재생해요.") : L("현재 클립을 반복해서 들어요.")).post()
            } label: {
                ZStack {
                    if session.repeatsCurrentClip {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(MellowDesignSystem.signatureOrange400.opacity(0.14))
                            .frame(width: 34, height: 34)
                    }
                    Image(systemName: session.repeatsCurrentClip ? "repeat.1" : "repeat")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(session.repeatsCurrentClip ? MellowDesignSystem.signatureOrange400 : EditorWorkspace.secondaryText)
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .accessibilityIdentifier("soundRepeat")
            .accessibilityLabel(L("현재 클립 반복"))
            .accessibilityValue(session.repeatsCurrentClip ? L("켬") : L("끔"))
            .accessibilityAddTraits(session.repeatsCurrentClip ? .isSelected : [])
        }
        .frame(height: 44)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func timeText(start: Double, length: Double) -> String {
        L("%@ / %@", PreviewTimeText.string(seconds: min(max(preview.currentSeconds - start, 0), length)), PreviewTimeText.string(seconds: length))
    }
}

/// The chosen music (or `음악 없음`) with `곡 변경` / `곡 선택`; opens the picker.
private struct SoundMusicRow: View {
    let session: SoundEditSession
    let isUnavailable: Bool
    let action: () -> Void

    var body: some View {
        let track = session.musicTrackID.flatMap(BundledMusicCatalog.track(id:))
        let title = session.musicTrackID == nil ? L("음악 없음") : (track?.title ?? L("알 수 없는 음악"))
        Button(action: action) {
            HStack(spacing: 10) {
                MusicArtwork(trackID: session.musicTrackID, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EditorWorkspace.primaryText)
                        .lineLimit(1)
                    if isUnavailable {
                        Text(L("음악을 재생할 수 없어요"))
                            .font(.caption2)
                            .foregroundStyle(EditorWorkspace.secondaryText)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                Text(session.musicTrackID == nil ? L("곡 선택") : L("곡 변경"))
                    .font(.footnote)
                    .foregroundStyle(EditorWorkspace.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(EditorWorkspace.secondaryText)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 50)
            .background(Color(white: 0.075), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .accessibilityIdentifier("soundMusicRow")
        .accessibilityLabel(L("배경음악, %@", title))
        .accessibilityHint(L("배경음악 목록을 열어요."))
    }
}

/// A quiet generated tile per track (no artwork ships with the music): a warm gradient varied by catalog position
/// and a note glyph; `음악 없음` is a muted speaker.
struct MusicArtwork: View {
    let trackID: String?
    let size: CGFloat
    /// The note glyph; off where the tile carries the audition play / stop symbol instead.
    var showsGlyph = true

    var body: some View {
        let index = trackID.flatMap { id in BundledMusicCatalog.tracks.firstIndex { $0.id == id } }
        ZStack {
            if let index {
                let hue = 0.02 + Double(index) * 0.061
                LinearGradient(colors: [Color(hue: hue, saturation: 0.55, brightness: 0.62), Color(hue: hue + 0.08, saturation: 0.6, brightness: 0.32)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if showsGlyph {
                    Image(systemName: "music.note").font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
                }
            } else {
                // `음악 없음` / unknown music: an outlined tile (a filled grey tile on the grey row measured as low
                // contrast in the accessibility audit).
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .strokeBorder(EditorWorkspace.secondaryText, lineWidth: 1)
                Image(systemName: trackID == nil ? "speaker.slash" : "music.note").font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(EditorWorkspace.primaryText)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// `배경음악` picker sheet: `음악 없음` and the ten bundled tracks with durations; the tile auditions (never selects),
/// the title selects (the sheet closes). Closing without choosing keeps the draft as it was.
struct MusicPickerSheet: View {
    let selectedTrackID: String?
    let audition: MusicAuditionPlayer
    let choose: (String?) -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("배경음악")).font(.headline).foregroundStyle(EditorWorkspace.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(EditorWorkspace.primaryText)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(EditorTextButtonStyle())
                .accessibilityIdentifier("musicPickerClose")
                .accessibilityLabel(L("목록 닫기"))
            }
            .padding(.leading, 18)
            .padding(.trailing, 8)
            .padding(.top, 10)
            Text(L("재생 버튼을 눌러 미리 듣고, 제목을 눌러 선택하세요."))
                .font(.footnote)
                .foregroundStyle(EditorWorkspace.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            ScrollView {
                VStack(spacing: 4) {
                    noMusicRow
                    ForEach(BundledMusicCatalog.tracks) { track in
                        trackRow(track)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
        }
        .background(Color(white: 0.11).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("musicPicker")
    }

    private var noMusicRow: some View {
        let selected = selectedTrackID == nil
        return Button { choose(nil) } label: {
            HStack(spacing: 12) {
                MusicArtwork(trackID: nil, size: 46)
                // Selection is the orange check and the tinted row; the title stays white for contrast on the tint.
                Text(L("음악 없음")).font(.body.weight(.medium))
                    .foregroundStyle(EditorWorkspace.primaryText)
                Spacer()
                PickerRadio(selected: selected)
            }
            .padding(6)
            .frame(minHeight: 58)
            .background(SelectedRowBackground(selected: selected))
            .contentShape(Rectangle())
        }
        .buttonStyle(EditorTextButtonStyle())
        .accessibilityIdentifier("musicNone")
        .accessibilityLabel(L("음악 없음"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func trackRow(_ track: BundledMusicTrack) -> some View {
        let selected = selectedTrackID == track.id
        let auditioning = audition.trackID == track.id
        let available = audition.isAvailable(track.id)
        return HStack(spacing: 12) {
            Button { audition.toggle(track.id) } label: {
                ZStack {
                    MusicArtwork(trackID: track.id, size: 46, showsGlyph: false)
                    Color.black.opacity(0.28).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Image(systemName: auditioning ? "stop.fill" : "play.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                }
                .frame(width: 46, height: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .disabled(!available)
            .accessibilityIdentifier("musicAudition-\(track.id)")
            .accessibilityLabel(auditioning ? L("미리 듣기 중지") : L("%@ 미리 듣기", track.title))
            Button { choose(track.id) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: track.title).font(.body.weight(.medium))
                            .foregroundStyle(EditorWorkspace.primaryText)
                            .lineLimit(1)
                        Text(auditioning ? L("미리 듣는 중") : (available ? track.durationText : L("사용할 수 없음")))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(auditioning ? EditorWorkspace.primaryText : EditorWorkspace.secondaryText)
                    }
                    Spacer()
                    PickerRadio(selected: selected)
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(EditorTextButtonStyle())
            .disabled(!available)
            .accessibilityIdentifier("musicChoose-\(track.id)")
            .accessibilityLabel(L("%@ 선택", track.title))
            .accessibilityValue(track.durationText)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
        .padding(6)
        .frame(minHeight: 58)
        .background(SelectedRowBackground(selected: selected))
        .opacity(available ? 1 : 0.5)
    }
}

private struct PickerRadio: View {
    let selected: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(selected ? MellowDesignSystem.signatureOrange400 : Color(white: 0.45), lineWidth: 1.5)
            if selected {
                Circle().fill(MellowDesignSystem.signatureOrange400)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(MellowDesignSystem.signatureForeground)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

/// The chosen row: a neutral raised fill with a thin orange outline (with the orange check), keeping white text at full
/// contrast.
private struct SelectedRowBackground: View {
    let selected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        if selected {
            shape.fill(Color(white: 0.17))
                .overlay(shape.strokeBorder(MellowDesignSystem.signatureOrange400.opacity(0.7), lineWidth: 1.5))
        } else {
            Color.clear
        }
    }
}
