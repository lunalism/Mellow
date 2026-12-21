import AVFoundation
import Foundation

/// Trim screen preview (Phase 7, B layout): one Clip's shared composition over its whole accepted editable range, so
/// item time equals Clip media time and a handle drag only seeks — no rebuild per drag. Playback runs from the draft
/// start and stops exactly at the draft end (`setPlaybackEnd`), audio included; nothing outside the selection plays.
///
/// Same rules as `EditorPreviewController`: the build runs off the Main Actor and a newer load drops a late result;
/// seeks are exact and chased (latest request wins); `isPlaying` is the playback intent; the media is registered as
/// in use from before the build until the item is dropped.
@Observable
@MainActor
final class TrimPreviewController: PreviewPlaybackEngineDelegate {
    enum Phase: Equatable { case idle, preparing, ready, failed }
    enum Edge: Equatable { case start, end }

    private(set) var phase: Phase = .idle
    /// Playback intent.
    private(set) var isPlaying = false
    /// The playhead, in Clip media time.
    private(set) var currentTime: CMTime = .zero
    /// The draft selection, in Clip media time.
    private(set) var selection = CMTimeRange.zero
    private(set) var isScrubbing = false

    @ObservationIgnored let engine: any PreviewPlaybackEngine
    @ObservationIgnored private let builder: any PreviewCompositionBuilding
    @ObservationIgnored private let usage: PreviewMediaUsageRegistry
    @ObservationIgnored private(set) var generation = 0
    @ObservationIgnored private var buildTask: Task<Void, Never>?
    @ObservationIgnored private var loadedUsageToken: UUID?
    @ObservationIgnored private var playWhenReady = false
    @ObservationIgnored private var seekTarget: CMTime?
    @ObservationIgnored private var isSeekInFlight = false
    @ObservationIgnored private(set) var isEngineRunning = false
    @ObservationIgnored private(set) var request: PreviewCompositionRequest?
    /// ADR-057: the edited Clip's committed original sound volume, so the edit mode sounds like the Project.
    @ObservationIgnored private var clipVolume = AudioVolume.originalDefault

    /// Half a 30 fps composition frame: "the frame before the end" when the end handle is shown.
    nonisolated static let halfFrame = CMTime(value: 1, timescale: 60)

    init(builder: any PreviewCompositionBuilding, usage: PreviewMediaUsageRegistry, engine: (any PreviewPlaybackEngine)? = nil) {
        self.builder = builder
        self.usage = usage
        self.engine = engine ?? AVPreviewPlaybackEngine()
        self.engine.delegate = self
    }

    var canTogglePlayback: Bool { phase != .idle && selection.duration > .zero }

    // MARK: Input

    /// Loads `clip` over `0 ..< editableEnd` and shows the start of `draft`. A different Clip / range rebuilds; the
    /// same Clip with only a new framing draft (Phase 7 Framing) rebuilds in place and keeps the playhead.
    func load(clip: VlogClip, orientation: ProjectOrientation, editableEnd: MediaTime, draft: ClipTrimSelection) {
        let request = PreviewCompositionRequest(projectID: clip.projectID, orientation: orientation,
                                                clips: [PreviewSourceClip(clip: clip, rangeStart: .zero, rangeDuration: editableEnd)],
                                                fadesAtProjectEnd: false)
        selection = Self.range(draft)
        clipVolume = clip.audioVolume
        guard request != self.request else { return }
        let reframesSameClip = self.request?.clips.first.map { $0.clipID == clip.id && $0.trimDuration == editableEnd } ?? false
        if !reframesSameClip || !CMTimeRangeContainsTime(selection, time: currentTime) { currentTime = selection.start }
        startBuild(request)
    }

    /// The draft changed. A handle drag (`showing`) pauses and shows that edge — the start frame, or the last frame
    /// before the end; otherwise the playhead is only kept inside the new selection.
    func updateSelection(_ draft: ClipTrimSelection, showing edge: Edge?) {
        selection = Self.range(draft)
        engine.setPlaybackEnd(selection.end)
        if let edge {
            pause()
            let time = edge == .start ? selection.start : CMTimeMaximum(selection.start, CMTimeSubtract(selection.end, Self.halfFrame))
            currentTime = time
            if phase == .ready { requestSeek(to: time) }
        } else if !CMTimeRangeContainsTime(selection, time: currentTime) {
            currentTime = selection.start
            if phase == .ready { requestSeek(to: selection.start) }
        }
    }

    // MARK: Transport

    func togglePlayback() { if isPlaying || playWhenReady { pause() } else { play() } }

    /// Plays the selection: from the playhead when it is inside the selection, otherwise from its start.
    func play() {
        guard canTogglePlayback else { return }
        switch phase {
        case .ready:
            isPlaying = true
            engine.setPlaybackEnd(selection.end)
            let latestStart = CMTimeSubtract(selection.end, Self.halfFrame)
            if CMTimeCompare(currentTime, selection.start) < 0 || CMTimeCompare(currentTime, latestStart) >= 0 {
                currentTime = selection.start
                requestSeek(to: selection.start)
            }
            syncEngine()
        case .preparing:
            playWhenReady = true
        case .failed:
            playWhenReady = true
            rebuild()
        case .idle:
            break
        }
    }

    func pause() {
        playWhenReady = false
        isPlaying = false
        syncEngine()
    }

    /// Playhead dragged on the filmstrip: playback stops; the frame follows (latest request wins).
    func beginScrub() {
        guard phase == .ready, !isScrubbing else { return }
        pause()
        isScrubbing = true
    }

    func scrub(toSeconds seconds: Double) {
        guard isScrubbing, seconds.isFinite else { return }
        let time = CMTimeClampToRange(CMTime(seconds: seconds, preferredTimescale: 600), range: selection)
        currentTime = time
        requestSeek(to: time)
    }

    func endScrub() {
        guard isScrubbing else { return }
        isScrubbing = false
        requestSeek(to: currentTime)
    }

    func appDidLeaveForeground() {
        if isScrubbing { endScrub() }
        pause()
    }

    /// The edit mode closed: release the item and the media usage.
    func suspend() {
        playWhenReady = false
        invalidate()
        request = nil
        phase = .idle
    }

    // MARK: Engine events

    func engineDidUpdateTime(_ time: CMTime) {
        guard phase == .ready, !isScrubbing, !isSeekInFlight, seekTarget == nil, time.isNumeric else { return }
        currentTime = CMTimeClampToRange(time, range: selection)
    }

    func engineWillDisplay(_ itemTime: CMTime) {}

    func engineDidStopPlayback() {
        guard phase == .ready else { return }
        playWhenReady = false
        isPlaying = false
        isEngineRunning = false
    }

    /// Reached the draft end: stopped there; the next Play starts again at the draft start.
    func engineDidPlayToEnd() {
        guard phase == .ready else { return }
        isPlaying = false
        isEngineRunning = false
        currentTime = selection.end
    }

    func engineDidFail() {
        guard phase == .ready || phase == .preparing else { return }
        playWhenReady = false
        invalidate()
        phase = .failed
    }

    // MARK: Internals

    private static func range(_ draft: ClipTrimSelection) -> CMTimeRange {
        CMTimeRange(start: draft.start.asCMTime, end: draft.end.asCMTime)
    }

    private func syncEngine() {
        let shouldRun = phase == .ready && isPlaying && !isScrubbing && seekTarget == nil && !isSeekInFlight
        guard shouldRun != isEngineRunning else { return }
        isEngineRunning = shouldRun
        if shouldRun { engine.play() } else { engine.pause() }
    }

    private func invalidate() {
        buildTask?.cancel()
        buildTask = nil
        generation += 1
        engine.pause()
        isEngineRunning = false
        engine.unload()
        if let token = loadedUsageToken {
            loadedUsageToken = nil
            let usage = self.usage
            Task { await usage.release(token) }
        }
        isPlaying = false
        isScrubbing = false
        seekTarget = nil
        isSeekInFlight = false
    }

    /// Retry after a failure: the same request again.
    private func rebuild() {
        guard let request else { return }
        startBuild(request)
    }

    /// Drops whatever is loaded and builds `request` (a newer start makes this one's result stale).
    private func startBuild(_ request: PreviewCompositionRequest) {
        invalidate()
        self.request = request
        phase = .preparing
        engine.setPlaybackEnd(selection.end)
        let generation = self.generation, token = UUID()
        let builder = self.builder, usage = self.usage
        buildTask = Task { [weak self] in
            await usage.register(request.mediaPaths, token: token)
            let result: Result<BuiltPreviewComposition, Error>
            do { result = .success(try await builder.build(request)) } catch { result = .failure(error) }
            guard let self else {
                await usage.release(token)
                return
            }
            self.finishBuild(result, generation: generation, token: token)
        }
    }

    private func finishBuild(_ result: Result<BuiltPreviewComposition, Error>, generation: Int, token: UUID) {
        guard generation == self.generation else {
            let usage = self.usage
            Task { await usage.release(token) }
            return
        }
        buildTask = nil
        switch result {
        case .success(let built):
            loadedUsageToken = token
            engine.load(built)
            engine.setPlaybackEnd(selection.end)
            if let clipID = built.request.clips.first?.clipID {
                engine.setAudioMix(built.audioMix(levels: PreviewAudioLevels(clipVolumes: [clipID: clipVolume])))
            }
            phase = .ready
            requestSeek(to: currentTime)
            if playWhenReady {
                playWhenReady = false
                play()
            }
        case .failure(let error):
            let usage = self.usage
            Task { await usage.release(token) }
            phase = .failed
            playWhenReady = false
            if !(error is CancellationError) {
                MellowLog.app.error("Trim preview composition failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    private func requestSeek(to time: CMTime) {
        seekTarget = time
        syncEngine()
        guard !isSeekInFlight else { return }
        issueNextSeek()
    }

    private func issueNextSeek() {
        guard let target = seekTarget else { return }
        isSeekInFlight = true
        let generation = self.generation
        engine.seek(to: target) { [weak self] _ in
            guard let self, generation == self.generation, self.isSeekInFlight else { return }
            self.isSeekInFlight = false
            if let next = self.seekTarget, next != target {
                self.issueNextSeek()
            } else {
                self.seekTarget = nil
                self.syncEngine()
            }
        }
    }
}
