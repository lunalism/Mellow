import AVFoundation
import Foundation

/// Editor preview playback (ADR-052, ARCHITECTURE §46): builds the shared composition for the current
/// Project state off the Main Actor, plays it, keeps position / duration / the playing Clip, and keeps
/// every asynchronous result tied to the state it was started for.
///
/// - Every state change that alters the composition request invalidates the loaded composition (a new
///   generation); late build results and late seek completions of an older generation are dropped.
/// - Seeks are chased: one seek in flight at a time, only the latest requested position is issued next.
/// - `isPlaying` is the user's playback intent, never the engine's momentary state: the engine runs only
///   while that intent holds and no scrub or seek is pending, so playback resumes once, from the settled
///   position, and the transport never shows a transient state while a scrub or seek settles.
/// - Media of a composition is registered as an active usage from before the build until the player has
///   dropped the item, so deferred cleanup never removes a file under it.
@Observable
@MainActor
final class EditorPreviewController: PreviewPlaybackEngineDelegate {
    enum Phase: Equatable {
        /// Nothing to play (no request, or suspended).
        case idle
        case preparing
        case ready
        /// The composition could not be built or played; Play tries again.
        case failed
    }

    private(set) var phase: Phase = .idle
    private(set) var eligibility: PreviewEligibility = .empty
    /// Playback intent: stays true through a scrub or seek of a playing preview.
    private(set) var isPlaying = false
    private(set) var currentTime: CMTime = .zero
    /// Duration of the current request (known before the build finishes).
    private(set) var duration: CMTime = .zero
    /// The Clip at the current position.
    private(set) var activeClipID: UUID?
    private(set) var isScrubbing = false
    /// True only inside `step(toSeconds:)`: a discrete change is not a live drag, so the timeline keeps its animated follow.
    @ObservationIgnored private var isSteppingDiscretely = false
    /// A live scrubber drag is in progress (finger down): the timeline centres each new Clip at once, unanimated.
    var isLiveScrubbing: Bool { isScrubbing && !isSteppingDiscretely }
    /// True while an editing interaction (reorder lift, commit, Add / Replace) holds playback (ADR-052).
    private(set) var isHeldByEditing = false
    /// ADR-057 Sound: the Clip whose span repeats (`현재 클립 반복`), or nil for continuous playback.
    private(set) var loopClipID: UUID?
    /// ADR-057: the live audio levels applied to the loaded composition.
    private(set) var audioLevels = PreviewAudioLevels.unity
    /// Clips of the loaded composition without an audio track.
    private(set) var clipsWithoutAudio: Set<UUID> = []
    /// The requested music could not be loaded; the preview plays without it.
    private(set) var isMusicUnavailable = false

    /// Called when playback (or scrubbing) moves into another Clip: the Editor selection follows.
    @ObservationIgnored var onActiveClipChange: ((UUID) -> Void)?

    @ObservationIgnored let engine: any PreviewPlaybackEngine
    @ObservationIgnored private let builder: any PreviewCompositionBuilding
    @ObservationIgnored private let usage: PreviewMediaUsageRegistry
    @ObservationIgnored private var plan: PreviewPlan?
    @ObservationIgnored private var timeline: PreviewTimeline?
    @ObservationIgnored private var selectedClipID: UUID?
    /// Identity of the current composition; bumped by every invalidation.
    @ObservationIgnored private(set) var generation = 0
    @ObservationIgnored private var buildTask: Task<Void, Never>?
    /// Usage token of the composition currently loaded into the engine.
    @ObservationIgnored private var loadedUsageToken: UUID?
    @ObservationIgnored private var playWhenReady = false
    @ObservationIgnored private var seekTarget: CMTime?
    @ObservationIgnored private var isSeekInFlight = false
    /// What the engine was last told: play / pause commands are issued only on a change of it.
    @ObservationIgnored private(set) var isEngineRunning = false
    /// Composition frame grid: the frame on screen at item time t is the one at floor(t / frameDuration).
    @ObservationIgnored private var frameDuration = VideoCompositionBuilder.frameDuration
    /// The composition loaded into the engine (its audio layout makes the live audio mix).
    @ObservationIgnored private var loaded: BuiltPreviewComposition?
    /// Live level changes are coalesced: at most one new audio mix per interval while a slider moves.
    @ObservationIgnored private var lastMixApplied: ContinuousClock.Instant?
    @ObservationIgnored private var pendingMixTask: Task<Void, Never>?
    static let mixInterval: Duration = .milliseconds(40)
    #if DEBUG
    /// Test observation: how many audio mixes were handed to the engine.
    @ObservationIgnored private(set) var appliedMixCount = 0
    /// EXPERIMENT (`-audioLiveMode`): Option A rig, the levels the composition loaded with (`identicalMix`), the
    /// auto-gain driver and the trace sampler.
    @ObservationIgnored private(set) var liveRig: LiveAudioRig?
    @ObservationIgnored private var loadedLevels: PreviewAudioLevels?
    @ObservationIgnored private var autoTask: Task<Void, Never>?
    @ObservationIgnored private var sampler: LiveAudioSampler?
    #endif

    init(builder: any PreviewCompositionBuilding, usage: PreviewMediaUsageRegistry, engine: (any PreviewPlaybackEngine)? = nil) {
        self.builder = builder
        self.usage = usage
        self.engine = engine ?? AVPreviewPlaybackEngine()
        self.engine.delegate = self
        #if DEBUG
        if LiveAudioMode.isTracing {
            sampler = LiveAudioSampler(player: self.engine.player) { [weak self] in self?.liveRig }
            if let sampler { LiveAudioSampler.all.append(sampler) }
        }
        #endif
    }

    // MARK: Derived presentation

    var canTogglePlayback: Bool {
        guard !isHeldByEditing else { return false }
        switch phase {
        case .ready, .preparing, .failed: return true
        case .idle: return false
        }
    }

    var canScrub: Bool { phase == .ready && !isHeldByEditing }

    var currentSeconds: Double { currentTime.isNumeric ? max(0, currentTime.seconds) : 0 }

    /// The timeline span of `clipID` (start, duration), when the plan contains it.
    func span(of clipID: UUID) -> (start: CMTime, duration: CMTime)? {
        timeline?.segments.first { $0.clipID == clipID }.map { ($0.start, $0.duration) }
    }
    var durationSeconds: Double { duration.isNumeric ? max(0, duration.seconds) : 0 }

    // MARK: State input

    /// The Editor's current plan and selection. A plan with a different request rebuilds; the same plan only
    /// records the selection (a selection change is applied through `selectClip`).
    func update(plan: PreviewPlan, selectedClipID: UUID?) {
        self.selectedClipID = selectedClipID
        guard plan != self.plan else { return }
        self.plan = plan
        eligibility = plan.eligibility
        rebuild()
    }

    /// The user selected `clipID` in the timeline: move to its start, keeping play / pause.
    func selectClip(_ clipID: UUID) {
        selectedClipID = clipID
        guard phase == .ready || phase == .preparing, clipID != activeClipID, let start = timeline?.start(of: clipID) else { return }
        activeClipID = clipID
        currentTime = start
        // While preparing, the finished build seeks to `currentTime`.
        if phase == .ready { requestSeek(to: start) }
    }

    // MARK: Audio (ADR-057)

    /// New live levels: applied to the playing composition as a new audio mix (coalesced while a slider moves); no
    /// rebuild, no seek, no playback change.
    func setAudioLevels(_ levels: PreviewAudioLevels) {
        guard levels != audioLevels else { return }
        audioLevels = levels
        #if DEBUG
        LiveAudioTrace.levelChanges += 1
        switch LiveAudioMode.current {
        case .uiOnly, .steppedAuto, .smoothAuto:
            return
        case .tap:
            if let liveRig {
                liveRig.apply(levels)
                return
            }
        case .baseline, .identicalMix:
            break
        }
        #endif
        guard pendingMixTask == nil else { return }
        let now = ContinuousClock.now
        if let last = lastMixApplied, now - last < Self.mixInterval {
            let wait = Self.mixInterval - (now - last)
            pendingMixTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: wait)
                guard let self, !Task.isCancelled else { return }
                self.pendingMixTask = nil
                self.applyAudioMix()
            }
        } else {
            applyAudioMix()
        }
    }

    private func applyAudioMix() {
        lastMixApplied = .now
        guard let loaded else { return }
        #if DEBUG
        if LiveAudioMode.current == .identicalMix, let loadedLevels {
            engine.setAudioMix(loaded.audioMix(levels: loadedLevels))
            appliedMixCount += 1
            return
        }
        #endif
        engine.setAudioMix(loaded.audioMix(levels: audioLevels))
        #if DEBUG
        appliedMixCount += 1
        #endif
    }

    #if DEBUG
    /// EXPERIMENT `steppedAuto` / `smoothAuto`: while the engine runs, the music volume follows a triangle and is
    /// applied by replacing the mix every 40 ms (stepped, or with a short ramp from the previous level).
    private func startAutoDriver() {
        autoTask?.cancel()
        let mode = LiveAudioMode.current
        guard mode == .steppedAuto || mode == .smoothAuto else { return }
        autoTask = Task { @MainActor [weak self] in
            var elapsed = 0.0
            var previous: PreviewAudioLevels?
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.mixInterval)
                guard let self, let loaded = self.loaded else { return }
                guard self.isEngineRunning else { continue }
                elapsed += 0.04
                var levels = self.audioLevels
                levels.musicVolume = LiveAudioMode.autoMusicVolume(elapsed: elapsed)
                guard levels != previous else { continue }
                if mode == .smoothAuto, let previous {
                    self.engine.setAudioMix(LiveAudioSplice.mix(layout: loaded.audio, old: previous, new: levels,
                                                                at: self.engine.currentTime.seconds))
                } else {
                    self.engine.setAudioMix(loaded.audioMix(levels: levels))
                }
                self.appliedMixCount += 1
                previous = levels
            }
        }
    }
    #endif

    /// `현재 클립 반복`: playback repeats `clipID`'s span (the matching part of the Project music with it); nil plays on
    /// through the Project. A position outside the span moves to its start (keeping play / pause).
    func setLoopClip(_ clipID: UUID?) {
        guard clipID != loopClipID else { return }
        loopClipID = clipID
        applyLoop()
    }

    private func applyLoop() {
        guard let loopClipID, let span = span(of: loopClipID) else {
            engine.setPlaybackEnd(nil)
            return
        }
        let end = CMTimeAdd(span.start, span.duration)
        engine.setPlaybackEnd(end)
        guard phase == .ready || phase == .preparing else { return }
        if CMTimeCompare(currentTime, span.start) < 0 || CMTimeCompare(currentTime, end) >= 0 || activeClipID != loopClipID {
            currentTime = span.start
            updateActiveClip(for: span.start)
            if phase == .ready { requestSeek(to: span.start) }
        }
    }

    /// Editing holds playback: playing stops first and transport stays disabled until released.
    func setHeldByEditing(_ held: Bool) {
        guard held != isHeldByEditing else { return }
        isHeldByEditing = held
        if held {
            if isScrubbing { endScrub() }
            pause()
        }
    }

    /// The app left the foreground: pause; never resume by itself.
    func appDidLeaveForeground() {
        if isScrubbing { endScrub() }
        pause()
    }

    /// The Editor left the screen: release the player item and every media usage. A later `update` rebuilds.
    func suspend() {
        plan = nil
        playWhenReady = false
        invalidate()
        phase = .idle
    }

    // MARK: Transport

    func togglePlayback() {
        if isPlaying || playWhenReady { pause() } else { play() }
    }

    func play() {
        guard canTogglePlayback else { return }
        switch phase {
        case .ready:
            playWhenReady = false
            isPlaying = true
            if let loopClipID, let span = span(of: loopClipID),
               CMTimeCompare(CMTimeAdd(currentTime, CMTime(value: 1, timescale: 60)), CMTimeAdd(span.start, span.duration)) >= 0
                || CMTimeCompare(currentTime, span.start) < 0 {
                currentTime = span.start
                updateActiveClip(for: span.start)
                requestSeek(to: span.start)
            } else if isAtEnd {
                currentTime = .zero
                updateActiveClip(for: .zero)
                requestSeek(to: .zero)   // the engine starts once this seek has settled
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
        let wasRunning = isEngineRunning
        playWhenReady = false
        isPlaying = false
        syncEngine()
        if wasRunning { settleActiveClipOnShownFrame() }
    }

    /// While playing, the selection moves to the next Clip one UI update ahead of the refresh that shows it
    /// (so highlight and video appear together). Stopped inside that window, the player keeps showing the
    /// previous Clip: the selection returns to the frame actually on screen, so an edit that follows a pause
    /// (Delete acts on the selection) targets the Clip the person saw.
    private func settleActiveClipOnShownFrame() {
        guard phase == .ready, seekTarget == nil, !isSeekInFlight, !isScrubbing else { return }
        let time = engine.currentTime
        guard time.isNumeric else { return }
        let clamped = CMTimeClampToRange(time, range: CMTimeRange(start: .zero, duration: duration))
        currentTime = clamped
        updateActiveClip(for: visibleFrame(at: clamped))
    }

    /// The engine holds while dragging; the playback intent (and the button) stays as it was.
    func beginScrub() {
        guard canScrub, !isScrubbing else { return }
        isScrubbing = true
        syncEngine()
    }

    /// Live position while dragging: the frame follows (latest request wins), so does the selection.
    func scrub(toSeconds seconds: Double) {
        guard isScrubbing, let timeline else { return }
        let clamped = min(max(0, seconds.isFinite ? seconds : 0), timeline.duration.seconds)
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        currentTime = time
        updateActiveClip(for: time)
        requestSeek(to: time)
    }

    /// Release: one exact seek to the released position; a playing preview resumes once that seek settles.
    func endScrub() {
        guard isScrubbing else { return }
        isScrubbing = false
        requestSeek(to: currentTime)
        syncEngine()
    }

    /// A discrete position change (VoiceOver increment / decrement): one exact seek, never a live drag.
    func step(toSeconds seconds: Double) {
        isSteppingDiscretely = true
        defer { isSteppingDiscretely = false }
        beginScrub()
        scrub(toSeconds: seconds)
        endScrub()
    }

    // MARK: Engine events

    func engineDidUpdateTime(_ time: CMTime) {
        // While a seek is pending the engine still reports the old position; the requested one stands.
        guard phase == .ready, !isScrubbing, !isSeekInFlight, seekTarget == nil, time.isNumeric else { return }
        let clamped = CMTimeClampToRange(time, range: CMTimeRange(start: .zero, duration: duration))
        currentTime = clamped
        if isEngineRunning {
            // The display-refresh path already switched at the frame that becomes visible; this later,
            // current-time reading may only catch up, never step back.
            advanceActiveClip(toFrameAt: clamped)
        } else {
            updateActiveClip(for: visibleFrame(at: clamped))
        }
    }

    /// Playing: switch the highlight (and everything following it) in the refresh where the player shows the
    /// new Clip's first frame, so UI and video change together. Never seeks; only moves forward.
    func engineWillDisplay(_ itemTime: CMTime) {
        guard phase == .ready, isEngineRunning, !isScrubbing, !isSeekInFlight, seekTarget == nil, itemTime.isNumeric else { return }
        let before = activeClipID
        advanceActiveClip(toFrameAt: CMTimeClampToRange(itemTime, range: CMTimeRange(start: .zero, duration: duration)))
        if PreviewSyncTrace.isEnabled, activeClipID != before, let index = timeline?.segments.firstIndex(where: { $0.clipID == activeClipID }) {
            PreviewSyncTrace.record("predicted", clip: index + 1, host: PreviewSyncTrace.predictedPresentation)
        }
    }

    /// The player stopped by itself (interruption, route change): the intent follows; nothing resumes it.
    func engineDidStopPlayback() {
        guard phase == .ready else { return }
        playWhenReady = false
        isPlaying = false
        isEngineRunning = false
    }

    func engineDidPlayToEnd() {
        guard phase == .ready else { return }
        if let loopClipID, let span = span(of: loopClipID) {
            // Repeat: back to the Clip's start and on (the intent stays playing; the engine resumes after the seek).
            isEngineRunning = false
            currentTime = span.start
            updateActiveClip(for: span.start)
            requestSeek(to: span.start)
            return
        }
        isPlaying = false
        isEngineRunning = false
        currentTime = duration
        if let timeline { updateActiveClip(for: timeline.duration) }
        #if DEBUG
        autoplayIfRequested()
        #endif
    }

    #if DEBUG
    /// Device sync measurement only (`-previewSyncAutoplay=<runs>`): plays the whole project `runs` times from
    /// its start, 2 s apart, with nobody touching the screen. Changes nothing but the playback position.
    @ObservationIgnored private var autoplayRuns: Int = {
        let prefix = "-previewSyncAutoplay="
        return ProcessInfo.processInfo.arguments.first { $0.hasPrefix(prefix) }.flatMap { Int($0.dropFirst(prefix.count)) } ?? 0
    }()

    private func autoplayIfRequested() {
        guard autoplayRuns > 0, phase == .ready, !isPlaying else { return }
        autoplayRuns -= 1
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, self.phase == .ready, !self.isPlaying, !self.isScrubbing else { return }
            if !self.isAtEnd, self.currentTime > .zero {
                self.currentTime = .zero
                self.updateActiveClip(for: .zero)
                self.requestSeek(to: .zero)
            }
            self.play()
        }
    }
    #endif

    func engineDidFail() {
        guard phase == .ready || phase == .preparing else { return }
        playWhenReady = false
        invalidate()
        phase = .failed
    }

    // MARK: Internals

    private var isAtEnd: Bool {
        guard duration > .zero else { return false }
        return CMTimeCompare(CMTimeAdd(currentTime, CMTime(value: 1, timescale: 60)), duration) >= 0
    }

    /// Runs the engine exactly when playback is intended and nothing is settling.
    private func syncEngine() {
        let shouldRun = phase == .ready && isPlaying && !isHeldByEditing && !isScrubbing && seekTarget == nil && !isSeekInFlight
        guard shouldRun != isEngineRunning else { return }
        isEngineRunning = shouldRun
        if shouldRun { engine.play() } else { engine.pause() }
    }

    /// The composition frame shown at `time`: the latest frame on the composition's frame grid at or before it.
    nonisolated static func visibleFrame(at time: CMTime, frameDuration: CMTime) -> CMTime {
        guard frameDuration.isNumeric, frameDuration > .zero, time.isNumeric else { return time }
        let frames = (time.seconds / frameDuration.seconds + 1e-9).rounded(.down)
        return CMTimeMultiplyByFloat64(frameDuration, multiplier: frames)
    }

    private func visibleFrame(at time: CMTime) -> CMTime { Self.visibleFrame(at: time, frameDuration: frameDuration) }

    private func advanceActiveClip(toFrameAt time: CMTime) {
        guard let timeline, let id = timeline.clipID(at: visibleFrame(at: time)) else { return }
        let index = { (clipID: UUID?) in timeline.segments.firstIndex { $0.clipID == clipID } }
        if let current = index(activeClipID), let next = index(id), next <= current { return }
        updateActiveClip(for: visibleFrame(at: time))
    }

    private func updateActiveClip(for time: CMTime) {
        guard let id = timeline?.clipID(at: time), id != activeClipID else { return }
        activeClipID = id
        onActiveClipChange?(id)
        if PreviewSyncTrace.isEnabled, isEngineRunning, let index = timeline?.segments.firstIndex(where: { $0.clipID == id }) {
            PreviewSyncTrace.record("selection", clip: index + 1)
        }
    }

    /// Drops the loaded composition and every in-flight result of it.
    private func invalidate() {
        buildTask?.cancel()
        buildTask = nil
        generation += 1
        engine.pause()
        isEngineRunning = false
        engine.unload()
        loaded = nil
        pendingMixTask?.cancel()
        pendingMixTask = nil
        #if DEBUG
        liveRig = nil
        autoTask?.cancel()
        autoTask = nil
        #endif
        if let token = loadedUsageToken {
            loadedUsageToken = nil
            let usage = self.usage
            Task { await usage.release(token) }
        }
        timeline = nil
        isPlaying = false
        isScrubbing = false
        seekTarget = nil
        isSeekInFlight = false
    }

    private func rebuild() {
        invalidate()
        guard let request = plan?.request else {
            phase = .idle
            duration = .zero
            currentTime = .zero
            activeClipID = nil
            playWhenReady = false
            return
        }
        // `playWhenReady` survives only for a Play pressed before / during preparation (or a retry after a
        // failure); a rebuild caused by an edit never resumes, editing paused first.
        phase = .preparing
        let pendingTimeline = PreviewTimeline(clips: request.clips)
        timeline = pendingTimeline
        duration = pendingTimeline.duration
        let start = selectedClipID.flatMap { pendingTimeline.start(of: $0) } ?? .zero
        currentTime = start
        activeClipID = pendingTimeline.clipID(at: start)

        let generation = self.generation
        let token = UUID()
        let builder = self.builder, usage = self.usage
        buildTask = Task { [weak self] in
            // Registered before any file is opened; released by whoever ends the usage (stale result here,
            // invalidation once loaded).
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
            timeline = built.timeline
            duration = built.timeline.duration
            frameDuration = built.videoComposition.frameDuration
            loadedUsageToken = token
            engine.load(built)
            loaded = built
            clipsWithoutAudio = built.audio.clipsWithoutAudio
            isMusicUnavailable = built.audio.isMusicUnavailable
            #if DEBUG
            loadedLevels = audioLevels
            if LiveAudioMode.current == .tap, let rig = LiveAudioRig(layout: built.audio, levels: audioLevels) {
                liveRig = rig
                lastMixApplied = .now
                engine.setAudioMix(rig.mix)
                LiveAudioTrace.record("rigInstalled", ["clipSegments": rig.clipProcessor?.segmentCount ?? 0, "musicLayers": rig.musicProcessors.count])
            } else {
                applyAudioMix()
            }
            startAutoDriver()
            #else
            applyAudioMix()
            #endif
            phase = .ready
            applyLoop()
            if currentTime > .zero { requestSeek(to: currentTime) }
            if playWhenReady {
                playWhenReady = false
                play()
            }
            #if DEBUG
            autoplayIfRequested()
            #endif
        case .failure(let error):
            let usage = self.usage
            Task { await usage.release(token) }
            phase = .failed
            playWhenReady = false
            if !(error is CancellationError) {
                MellowLog.app.error("Preview composition failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// A playing engine holds while the seek settles, so nothing of the old position is heard or shown.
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
            // A completion of an older composition, or of a seek the chase already superseded, changes nothing.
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
