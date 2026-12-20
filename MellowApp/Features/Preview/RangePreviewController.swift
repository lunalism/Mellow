import AVFoundation
import Foundation

/// ADR-058 range step preview: the whole source file as it is (uncropped, its own audio, no music), played only inside
/// the draft range — from the range start (or the playhead inside it) to the range end, where it stops; the next Play
/// starts again at the range start. Same engine and audio-session rules as the Editor preview.
///
/// Seeking (owner iPhone 12 report 2026-12-18: late response on long-GOP 10-bit HDR sources): while a finger drags, each
/// change asks for an *interactive* seek — a bounded tolerance (`interactiveTolerance`) on the side of the shown time
/// that stays inside the range, so the decoder may stop at a nearby frame instead of decoding up to the exact one, and
/// the frame shown is never outside the selection. Releasing the finger (`settle`) asks once for the *exact* frame of
/// the dragged boundary. Requests are chased (one seek in flight; only the latest pending request is issued next), a
/// request that is already shown or already pending is not issued again, and Play does not seek when the exact start
/// is already on screen. An exact request never waits behind an interactive seek still in flight (owner iPhone 12
/// report 2026-12-20: a drag seek on a long-GOP source took up to 2 s and held back the frame of the release): it is
/// issued at once, the player cancels the interactive seek, and that seek's completion is ignored. The selected times
/// themselves are never rounded: only what the preview shows during a drag is.
///
/// Every engine callback is checked against `generation`, so nothing from a previous source (or after `suspend`)
/// reaches the current one, and a completion that is not the in-flight seek changes nothing.
@Observable
@MainActor
final class RangePreviewController: PreviewPlaybackEngineDelegate {
    enum Precision: Equatable { case interactive, exact }

    private struct SeekRequest: Equatable {
        let time: CMTime
        let precision: Precision
        let before: CMTime
        let after: CMTime
    }

    /// Largest distance an interactive seek may land from the asked time (on the side inside the range).
    static let interactiveTolerance = 0.5

    private(set) var isPlaying = false
    /// Source seconds of the frame on screen (playback position or the last seek target).
    private(set) var time: Double = 0
    private(set) var isLoaded = false
    private(set) var didFail = false

    @ObservationIgnored let engine: any PreviewPlaybackEngine
    @ObservationIgnored private(set) var sourceURL: URL?
    @ObservationIgnored private var range: ClosedRange<Double> = 0...0
    @ObservationIgnored private(set) var generation = 0
    @ObservationIgnored private var seekTarget: SeekRequest?
    @ObservationIgnored private var inFlight: SeekRequest?
    /// The exact time on screen after the last exact seek (nil while unknown, moving or after an interactive seek).
    @ObservationIgnored private var exactShown: CMTime?
    @ObservationIgnored private var isEngineRunning = false
    /// Called with the playback position while playing (the session's playhead follows it).
    @ObservationIgnored var onTime: ((Double) -> Void)?

    #if DEBUG
    @ObservationIgnored private var probe: RangeFrameProbe?
    @ObservationIgnored private var traceSeq = 0
    @ObservationIgnored private var traceStart: CFTimeInterval = 0
    #endif

    init(engine: (any PreviewPlaybackEngine)? = nil) {
        self.engine = engine ?? AVPreviewPlaybackEngine()
        self.engine.delegate = self
        #if DEBUG
        probe = RangeFrameProbe(player: self.engine.player)
        // `automaticallyWaitsToMinimizeStalling` stays at the system default unless a measurement run asks otherwise.
        if ProcessInfo.processInfo.arguments.contains("-rangeStallWait=off") { self.engine.setWaitsToMinimizeStalling(false) }
        RangePerfTrace.record("config", ["stallWait": !ProcessInfo.processInfo.arguments.contains("-rangeStallWait=off"),
                                         "interactiveTolerance": Self.interactiveTolerance])
        #endif
    }

    /// DEBUG trace: one user intent (drag change, release, navigation, play tap) starts a numbered measurement.
    private func traceIntent(_ event: String, _ fields: [String: Any] = [:]) {
        #if DEBUG
        guard RangePerfTrace.isEnabled else { return }
        traceSeq += 1
        traceStart = CACurrentMediaTime()
        var fields = fields
        fields["seq"] = traceSeq
        RangePerfTrace.record(event, fields)
        #endif
    }

    /// Loads `url` (a different source drops the previous item first) and shows `playhead` of `range` exactly.
    func load(_ url: URL, range: ClosedRange<Double>, playhead: Double) {
        if url != sourceURL {
            invalidate()
            sourceURL = url
            engine.loadSource(url)
            isLoaded = true
            didFail = false
        }
        show(range: range, playhead: playhead, precision: .exact)
    }

    /// The draft changed: pause and show `playhead` — `.interactive` while a finger drags, `.exact` otherwise.
    func show(range: ClosedRange<Double>, playhead: Double, precision: Precision = .exact) {
        traceIntent("show", ["playhead": playhead, "exact": precision == .exact])
        self.range = range
        engine.setPlaybackEnd(Self.cm(range.upperBound))
        pause()
        time = playhead
        requestSeek(to: playhead, precision: precision)
    }

    /// The finger lifted: the exact frame of the shown time (nothing to do when it is already shown or pending).
    func settle() {
        guard isLoaded, !isPlaying else { return }
        traceIntent("settle", ["playhead": time])
        requestSeek(to: time, precision: .exact)
    }

    func togglePlayback() { isPlaying ? pause() : play() }

    func play() {
        guard isLoaded, !didFail, range.upperBound > range.lowerBound else { return }
        traceIntent("playTap", ["playhead": time])
        #if DEBUG
        probe?.expectFrame("play", seq: traceSeq, start: traceStart)
        #endif
        isPlaying = true
        engine.setPlaybackEnd(Self.cm(range.upperBound))
        // From the range start unless the playhead is inside it (and not on its last frame). An interactive frame on
        // screen is replaced by the exact one before playing.
        if time < range.lowerBound || time >= range.upperBound - RangeTiming.lastFrame {
            time = range.lowerBound
        }
        requestSeek(to: time, precision: .exact)
        syncEngine()
    }

    func pause() {
        let wasRunning = isEngineRunning
        isPlaying = false
        syncEngine()
        // Stopped mid-range: the frame on screen is the player's own time, so resuming needs no seek.
        let current = engine.currentTime
        if wasRunning, seekTarget == nil, inFlight == nil, current.isNumeric {
            time = min(max(current.seconds, range.lowerBound), range.upperBound)
            exactShown = Self.cm(time)
            onTime?(time)
        }
    }

    /// The screen closed or the app left the foreground for good: stop audio, drop the item.
    func suspend() {
        invalidate()
        sourceURL = nil
        isLoaded = false
    }

    // MARK: Engine events

    func engineDidUpdateTime(_ time: CMTime) {
        guard isPlaying, seekTarget == nil, inFlight == nil, time.isNumeric else { return }
        let seconds = min(max(time.seconds, range.lowerBound), range.upperBound)
        self.time = seconds
        onTime?(seconds)
    }

    func engineWillDisplay(_ itemTime: CMTime) {}

    func engineDidStopPlayback() {
        isPlaying = false
        isEngineRunning = false
        exactShown = nil
    }

    /// Reached the range end: stopped; the playhead returns to the range start (the next Play replays the range).
    func engineDidPlayToEnd() {
        isPlaying = false
        isEngineRunning = false
        exactShown = nil
        time = range.lowerBound
        onTime?(range.lowerBound)
        requestSeek(to: range.lowerBound, precision: .exact)
    }

    func engineDidFail() {
        invalidate()
        didFail = true
    }

    // MARK: Internals

    private static func cm(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }

    private func syncEngine() {
        let shouldRun = isLoaded && isPlaying && seekTarget == nil && inFlight == nil
        guard shouldRun != isEngineRunning else { return }
        isEngineRunning = shouldRun
        if shouldRun {
            exactShown = nil
            engine.play()
        } else {
            engine.pause()
        }
    }

    private func invalidate() {
        generation += 1
        engine.pause()
        engine.unload()
        isEngineRunning = false
        isPlaying = false
        seekTarget = nil
        inFlight = nil
        exactShown = nil
    }

    /// The request for `seconds`: exact, or interactive with its tolerance only on the side that stays in the range.
    private func request(_ seconds: Double, _ precision: Precision) -> SeekRequest {
        let time = Self.cm(seconds)
        guard precision == .interactive else { return SeekRequest(time: time, precision: .exact, before: .zero, after: .zero) }
        let before = min(Self.interactiveTolerance, max(0, seconds - range.lowerBound))
        let after = min(Self.interactiveTolerance, max(0, range.upperBound - RangeTiming.lastFrame - seconds))
        return SeekRequest(time: time, precision: .interactive, before: Self.cm(before), after: Self.cm(after))
    }

    private func requestSeek(to seconds: Double, precision: Precision) {
        guard isLoaded else { return }
        let request = request(seconds, precision)
        if request.precision == .exact {
            // Already on screen or already on its way: not issued again.
            let pendingSame = seekTarget == request || (seekTarget == nil && inFlight == request)
            if pendingSame || (seekTarget == nil && inFlight == nil && exactShown == request.time) {
                RangePerfTrace.record("seekSkipped", ["target": seconds])
                syncEngine()
                return
            }
        }
        seekTarget = request
        exactShown = nil
        syncEngine()
        // An exact request supersedes an interactive seek in flight (the player cancels it; its completion no longer
        // matches `inFlight` and changes nothing). Interactive requests and exact seeks in flight keep the chase.
        let supersedes = request.precision == .exact && inFlight?.precision == .interactive
        guard inFlight == nil || supersedes else { return }
        #if DEBUG
        if supersedes { RangePerfTrace.record("seekSuperseded", ["seq": traceSeq]) }
        #endif
        issueNextSeek()
    }

    private func issueNextSeek() {
        guard let target = seekTarget else { return }
        seekTarget = nil
        inFlight = target
        let generation = self.generation
        #if DEBUG
        let seq = traceSeq, start = traceStart, issued = CACurrentMediaTime()
        RangePerfTrace.record("seekIssued", ["seq": seq, "target": target.time.seconds, "exact": target.precision == .exact,
                                             "before": target.before.seconds, "after": target.after.seconds])
        #endif
        engine.seek(to: target.time, toleranceBefore: target.before, toleranceAfter: target.after) { [weak self] finished in
            #if DEBUG
            RangePerfTrace.record("seekDone", ["seq": seq, "finished": finished, "ms": (CACurrentMediaTime() - issued) * 1000,
                                               "exact": target.precision == .exact, "stale": generation != self?.generation])
            #endif
            guard let self, generation == self.generation, self.inFlight == target else { return }
            self.inFlight = nil
            #if DEBUG
            if finished, !self.isPlaying, self.seekTarget == nil {
                self.probe?.expectFrame(target.precision == .exact ? "exact" : "interactive", seq: seq, start: start)
            }
            #endif
            if self.seekTarget != nil {
                self.issueNextSeek()
            } else {
                if finished, target.precision == .exact { self.exactShown = target.time }
                self.syncEngine()
            }
        }
    }
}

enum RangeTiming {
    /// One 30 fps frame: "at the end" for replay purposes.
    static let lastFrame = 1.0 / 30
}
