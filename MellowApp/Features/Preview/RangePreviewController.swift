import AVFoundation
import Foundation

/// ADR-058 range step preview: the whole source file as it is (uncropped, its own audio, no music), played only inside
/// the draft range — from the range start (or the playhead inside it) to the range end, where it stops; the next Play
/// starts again at the range start. A handle / filmstrip drag pauses and shows the dragged boundary with exact,
/// chased seeks (latest request wins). Same engine and audio-session rules as the Editor preview.
///
/// Every engine callback is checked against `generation`, so nothing from a previous source (or after `suspend`)
/// reaches the current one.
@Observable
@MainActor
final class RangePreviewController: PreviewPlaybackEngineDelegate {
    private(set) var isPlaying = false
    /// Source seconds of the frame on screen (playback position or the last seek target).
    private(set) var time: Double = 0
    private(set) var isLoaded = false
    private(set) var didFail = false

    @ObservationIgnored let engine: any PreviewPlaybackEngine
    @ObservationIgnored private(set) var sourceURL: URL?
    @ObservationIgnored private var range: ClosedRange<Double> = 0...0
    @ObservationIgnored private(set) var generation = 0
    @ObservationIgnored private var seekTarget: CMTime?
    @ObservationIgnored private var isSeekInFlight = false
    @ObservationIgnored private var isEngineRunning = false
    /// Called with the playback position while playing (the session's playhead follows it).
    @ObservationIgnored var onTime: ((Double) -> Void)?

    init(engine: (any PreviewPlaybackEngine)? = nil) {
        self.engine = engine ?? AVPreviewPlaybackEngine()
        self.engine.delegate = self
    }

    /// Loads `url` (a different source drops the previous item first) and shows `playhead` of `range`.
    func load(_ url: URL, range: ClosedRange<Double>, playhead: Double) {
        if url != sourceURL {
            invalidate()
            sourceURL = url
            engine.loadSource(url)
            isLoaded = true
            didFail = false
        }
        show(range: range, playhead: playhead)
    }

    /// The draft changed (drag, overview, navigation): pause and show `playhead`.
    func show(range: ClosedRange<Double>, playhead: Double) {
        self.range = range
        engine.setPlaybackEnd(Self.cm(range.upperBound))
        pause()
        time = playhead
        requestSeek(to: Self.cm(playhead))
    }

    func togglePlayback() { isPlaying ? pause() : play() }

    func play() {
        guard isLoaded, !didFail, range.upperBound > range.lowerBound else { return }
        isPlaying = true
        engine.setPlaybackEnd(Self.cm(range.upperBound))
        // From the range start unless the playhead is inside it (and not on its last frame).
        if time < range.lowerBound || time >= range.upperBound - RangeTiming.lastFrame {
            time = range.lowerBound
            requestSeek(to: Self.cm(range.lowerBound))
        }
        syncEngine()
    }

    func pause() {
        isPlaying = false
        syncEngine()
    }

    /// The screen closed or the app left the foreground for good: stop audio, drop the item.
    func suspend() {
        invalidate()
        sourceURL = nil
        isLoaded = false
    }

    // MARK: Engine events

    func engineDidUpdateTime(_ time: CMTime) {
        guard isPlaying, seekTarget == nil, !isSeekInFlight, time.isNumeric else { return }
        let seconds = min(max(time.seconds, range.lowerBound), range.upperBound)
        self.time = seconds
        onTime?(seconds)
    }

    func engineWillDisplay(_ itemTime: CMTime) {}

    func engineDidStopPlayback() {
        isPlaying = false
        isEngineRunning = false
    }

    /// Reached the range end: stopped; the playhead returns to the range start (the next Play replays the range).
    func engineDidPlayToEnd() {
        isPlaying = false
        isEngineRunning = false
        time = range.lowerBound
        onTime?(range.lowerBound)
        requestSeek(to: Self.cm(range.lowerBound))
    }

    func engineDidFail() {
        invalidate()
        didFail = true
    }

    // MARK: Internals

    private static func cm(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }

    private func syncEngine() {
        let shouldRun = isLoaded && isPlaying && seekTarget == nil && !isSeekInFlight
        guard shouldRun != isEngineRunning else { return }
        isEngineRunning = shouldRun
        if shouldRun { engine.play() } else { engine.pause() }
    }

    private func invalidate() {
        generation += 1
        engine.pause()
        engine.unload()
        isEngineRunning = false
        isPlaying = false
        seekTarget = nil
        isSeekInFlight = false
    }

    private func requestSeek(to time: CMTime) {
        guard isLoaded else { return }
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

enum RangeTiming {
    /// One 30 fps frame: "at the end" for replay purposes.
    static let lastFrame = 1.0 / 30
}
