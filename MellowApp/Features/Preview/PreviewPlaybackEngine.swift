import AVFoundation
import Foundation
import QuartzCore
import UIKit

/// What the playback engine reports back. Always delivered on the Main Actor.
@MainActor
protocol PreviewPlaybackEngineDelegate: AnyObject {
    func engineDidUpdateTime(_ time: CMTime)
    /// Once per display refresh while playing: the item time the player will show at the refresh where UI
    /// changes made now appear (UIKit's estimated presentation time of this UI update, mapped through the
    /// player's timebase; `PreviewSyncMode.baseline`: the display link's `targetTimestamp`).
    func engineWillDisplay(_ itemTime: CMTime)
    /// The player stopped without being told to (interruption, route change). Not sent for `pause()`.
    func engineDidStopPlayback()
    func engineDidPlayToEnd()
    func engineDidFail()
}

/// The thin player surface the preview controller drives. The AVPlayer implementation below is the only
/// production one; unit tests substitute a scripted engine to make seek / callback ordering deterministic.
@MainActor
protocol PreviewPlaybackEngine: AnyObject {
    var delegate: PreviewPlaybackEngineDelegate? { get set }
    /// The player a video layer renders, or nil for engines that have none.
    var player: AVPlayer? { get }
    func load(_ composition: BuiltPreviewComposition)
    /// ADR-058 range step: plays a source file as it is (its own tracks, preferred transform and audio; no
    /// composition, no music).
    func loadSource(_ url: URL)
    /// Drops the current item; the engine holds no reference to its media afterwards.
    func unload()
    func play()
    func pause()
    /// The item time the player is at (after `pause()`: the time of the frame it keeps showing).
    var currentTime: CMTime { get }
    /// Exact seek (zero tolerance). `completion` runs once on the Main Actor; `false` = superseded / not finished.
    func seek(to time: CMTime, completion: @escaping @MainActor (Bool) -> Void)
    /// ADR-058 range step drags: a seek that may land anywhere in `time - before ... time + after`.
    func seek(to time: CMTime, toleranceBefore before: CMTime, toleranceAfter after: CMTime, completion: @escaping @MainActor (Bool) -> Void)
    /// `AVPlayer.automaticallyWaitsToMinimizeStalling` (DEBUG measurement runs of the range step only).
    func setWaitsToMinimizeStalling(_ value: Bool)
    /// Forward playback stops at `time` (and reports `engineDidPlayToEnd`); nil = the item's end. Applies to the
    /// loaded item and to any item loaded later (Trim range playback, Phase 7).
    func setPlaybackEnd(_ time: CMTime?)
    /// ADR-057: the loaded item's audio mix (nil = unprocessed). Replaced live; the composition is not rebuilt.
    func setAudioMix(_ mix: AVAudioMix?)
}

extension PreviewPlaybackEngine {
    func setAudioMix(_ mix: AVAudioMix?) {}
    func loadSource(_ url: URL) {}
    func setWaitsToMinimizeStalling(_ value: Bool) {}
    /// Engines without tolerant seeking seek exactly.
    func seek(to time: CMTime, toleranceBefore before: CMTime, toleranceAfter after: CMTime, completion: @escaping @MainActor (Bool) -> Void) {
        seek(to: time, completion: completion)
    }
}

/// AVPlayer-backed engine. Owns the player, its item observation and the audio-session category for
/// preview playback (ADR-052: plays with the Ring / Silent switch on; no background audio).
@MainActor
final class AVPreviewPlaybackEngine: PreviewPlaybackEngine {
    weak var delegate: PreviewPlaybackEngineDelegate?
    let avPlayer = AVPlayer()
    var player: AVPlayer? { avPlayer }

    private var timeObserver: Any?
    private var boundaryObserver: Any?
    /// Run only while the player plays (see `engineWillDisplay`): the update link, or the display link when
    /// no window scene is available (or in `PreviewSyncMode.baseline`).
    private var updateLink: UIUpdateLink?
    private var displayLink: CADisplayLink?
    /// Clip start times of the loaded composition and its frame duration (sync trace).
    private var clipStarts: [CMTime] = []
    private var frameDuration = CMTime(value: 1, timescale: 30)
    private var statusObservation: NSKeyValueObservation?
    private var controlObservation: NSKeyValueObservation?
    private var itemObservers: [NSObjectProtocol] = []
    private var sessionObservers: [NSObjectProtocol] = []
    private var wantsPlayback = false
    private var playbackEnd: CMTime?
    private var isAudioSessionReady = false
    private var isActivatingAudioSession = false

    /// Time publication cadence: fine enough for the selection to follow Clip boundaries, coarse enough to
    /// keep SwiftUI updates cheap on iPhone 12.
    static let timeUpdateInterval = CMTime(value: 1, timescale: 20)

    init() {
        avPlayer.actionAtItemEnd = .pause
        avPlayer.preventsDisplaySleepDuringVideoPlayback = true
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: Self.timeUpdateInterval, queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.delegate?.engineDidUpdateTime(time) }
        }
        // The hop to the Main Actor is late by design; the player's state is re-read there instead of the
        // value captured here, so a stale "paused" from before a later play() is never reported.
        controlObservation = avPlayer.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.checkForExternalStop() }
        }
        let center = NotificationCenter.default
        sessionObservers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init) == .began
            // Interruption: stop and stay stopped; preview never resumes by itself.
            guard began else { return }
            MainActor.assumeIsolated {
                guard let self, self.wantsPlayback else { return }
                self.pause()
                self.delegate?.engineDidStopPlayback()
            }
        })
        sessionObservers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isAudioSessionReady = false
                self?.delegate?.engineDidFail()
            }
        })
    }

    deinit {
        if let timeObserver { avPlayer.removeTimeObserver(timeObserver) }
        for observer in itemObservers + sessionObservers { NotificationCenter.default.removeObserver(observer) }
    }

    func load(_ composition: BuiltPreviewComposition) {
        let item = AVPlayerItem(asset: composition.asset)
        item.videoComposition = composition.videoComposition
        install(item)
        // Clip starts after the first: the Editor highlight switches on the boundary itself instead of up to
        // one periodic interval later.
        clipStarts = composition.timeline.segments.map(\.start)
        frameDuration = composition.videoComposition.frameDuration
        // Sync trace only: when the player itself crosses each Clip start.
        let starts = composition.timeline.segments.dropFirst().map { NSValue(time: $0.start) }
        if PreviewSyncTrace.isEnabled, !starts.isEmpty {
            boundaryObserver = avPlayer.addBoundaryTimeObserver(forTimes: starts, queue: .main) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.traceBoundary(at: self.avPlayer.currentTime())
                }
            }
        }
    }

    func loadSource(_ url: URL) {
        install(AVPlayerItem(asset: AVURLAsset(url: url)))
        clipStarts = [.zero]
    }

    private func install(_ item: AVPlayerItem) {
        unload()
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.itemFailed(item) }
        }
        let center = NotificationCenter.default
        itemObservers.append(center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.wantsPlayback = false
                self?.stopDisplayLink()
                self?.delegate?.engineDidPlayToEnd()
            }
        })
        itemObservers.append(center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.itemFailed(item) }
        })
        item.forwardPlaybackEndTime = playbackEnd ?? .invalid
        avPlayer.replaceCurrentItem(with: item)
    }

    func unload() {
        wantsPlayback = false
        stopDisplayLink()
        avPlayer.pause()
        if let boundaryObserver {
            avPlayer.removeTimeObserver(boundaryObserver)
            self.boundaryObserver = nil
        }
        statusObservation = nil
        for observer in itemObservers { NotificationCenter.default.removeObserver(observer) }
        itemObservers.removeAll()
        avPlayer.currentItem?.cancelPendingSeeks()
        avPlayer.replaceCurrentItem(with: nil)
    }

    func play() {
        wantsPlayback = true
        // Re-checked every time: another feature (the capture session) may have changed the category since.
        guard isAudioSessionReady, AVAudioSession.sharedInstance().category == .playback else {
            activateAudioSessionThenPlay()
            return
        }
        startPlayer()
    }

    func pause() {
        wantsPlayback = false
        stopDisplayLink()
        avPlayer.pause()
    }

    var currentTime: CMTime { avPlayer.currentTime() }

    func setPlaybackEnd(_ time: CMTime?) {
        playbackEnd = time
        avPlayer.currentItem?.forwardPlaybackEndTime = time ?? .invalid
    }

    func setAudioMix(_ mix: AVAudioMix?) {
        avPlayer.currentItem?.audioMix = mix
        #if DEBUG
        LiveAudioTrace.mixReplacements += 1
        #endif
    }

    private func startPlayer() {
        avPlayer.play()
        guard displayLink == nil, updateLink == nil else { return }
        if PreviewSyncMode.current.usesUpdateLink, let scene = Self.activeWindowScene() {
            // The UI update's own estimate of when its changes reach the screen, so the selection is made
            // for the refresh that actually shows it (UIKit commit → render → display), not the refresh
            // by which the commit is due.
            let link = UIUpdateLink(windowScene: scene)
            link.addAction(to: .beforeCADisplayLinkDispatch) { [weak self] _, info in
                self?.willDisplay(atHostTime: info.estimatedPresentationTime)
            }
            link.requiresContinuousUpdates = true
            link.isEnabled = true
            updateLink = link
            PreviewSyncTrace.recordMode(PreviewSyncMode.current.rawValue)
            return
        }
        PreviewSyncTrace.recordMode(PreviewSyncMode.current == .baseline ? "baseline" : "\(PreviewSyncMode.current.rawValue)-displayLinkFallback")
        let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        updateLink?.isEnabled = false
        updateLink = nil
        displayLink?.invalidate()
        displayLink = nil
    }

    private static func activeWindowScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    fileprivate func displayLinkTick(_ link: CADisplayLink) {
        willDisplay(atHostTime: Self.firstReachableRefresh(timestamp: link.timestamp, target: link.targetTimestamp, now: CACurrentMediaTime()))
    }

    private func willDisplay(atHostTime display: CFTimeInterval) {
        guard wantsPlayback, let timebase = avPlayer.currentItem?.timebase else { return }
        let itemTime = CMSyncConvertTime(CMTime(seconds: display, preferredTimescale: 1_000_000_000), from: CMClockGetHostTimeClock(), to: timebase)
        if PreviewSyncTrace.isEnabled {
            PreviewSyncTrace.predictedPresentation = display
            PreviewSyncTrace.record("tickLead", clip: Int(((display - CACurrentMediaTime()) * 1000).rounded()))
        }
        delegate?.engineWillDisplay(itemTime)
    }

    /// The display refresh at which a UI change made `now` appears: the display link's `targetTimestamp` when
    /// the callback runs on time (the normal case on device), otherwise — a callback delivered after its target
    /// has passed (observed on the Simulator) — the next refresh on the same grid still ahead of `now`.
    nonisolated static func firstReachableRefresh(timestamp: CFTimeInterval, target: CFTimeInterval, now: CFTimeInterval) -> CFTimeInterval {
        let period = target - timestamp
        guard period > 0, target <= now else { return target }
        return target + period * ((now - target) / period).rounded(.down) + period
    }

    func seek(to time: CMTime, completion: @escaping @MainActor (Bool) -> Void) {
        guard avPlayer.currentItem != nil else {
            completion(false)
            return
        }
        avPlayer.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { finished in
            Task { @MainActor in completion(finished) }
        }
    }

    func seek(to time: CMTime, toleranceBefore before: CMTime, toleranceAfter after: CMTime, completion: @escaping @MainActor (Bool) -> Void) {
        guard avPlayer.currentItem != nil else {
            completion(false)
            return
        }
        avPlayer.seek(to: time, toleranceBefore: before, toleranceAfter: after) { finished in
            Task { @MainActor in completion(finished) }
        }
    }

    func setWaitsToMinimizeStalling(_ value: Bool) {
        avPlayer.automaticallyWaitsToMinimizeStalling = value
    }

    /// Sync trace: when the boundary callback ran, and when the new Clip's first composed frame was due on
    /// screen (the timebase reaching that frame's presentation time).
    private func traceBoundary(at now: CMTime) {
        guard PreviewSyncTrace.isEnabled, let timebase = avPlayer.currentItem?.timebase,
              let index = clipStarts.lastIndex(where: { CMTimeCompare($0, CMTimeAdd(now, CMTime(value: 1, timescale: 60))) <= 0 }),
              index > 0 else { return }
        PreviewSyncTrace.record("boundary", clip: index + 1)
        let start = clipStarts[index]
        let frames = (start.seconds / frameDuration.seconds).rounded(.up)
        let firstFrame = CMTimeMultiplyByFloat64(frameDuration, multiplier: frames)
        PreviewSyncTrace.record("due", clip: index + 1, host: PreviewSyncTrace.hostTime(of: firstFrame, timebase: timebase))
    }

    /// Playback was wanted, the audio session is not being prepared, yet the player is paused now: something
    /// outside the preview stopped it.
    private func checkForExternalStop() {
        guard wantsPlayback, !isActivatingAudioSession, avPlayer.currentItem != nil, avPlayer.timeControlStatus == .paused else { return }
        wantsPlayback = false
        stopDisplayLink()
        delegate?.engineDidStopPlayback()
    }

    private func itemFailed(_ item: AVPlayerItem) {
        guard item === avPlayer.currentItem else { return }
        MellowLog.app.error("Preview playback failed: \(String(describing: item.error.map { ($0 as NSError).domain }), privacy: .public) \((item.error as NSError?)?.code ?? 0, privacy: .public)")
        delegate?.engineDidFail()
    }

    /// `.playback` so preview is audible with the Ring / Silent switch on (ADR-052). Configured off the Main
    /// Actor; playback starts afterwards only if it is still wanted. A failure to configure still plays
    /// (with the system default behaviour) rather than refusing preview.
    private func activateAudioSessionThenPlay() {
        guard !isActivatingAudioSession else { return }
        isActivatingAudioSession = true
        Task { @MainActor [weak self] in
            await Task.detached(priority: .userInitiated) {
                let session = AVAudioSession.sharedInstance()
                do {
                    try session.setCategory(.playback, mode: .moviePlayback)
                    try session.setActive(true)
                } catch {
                    MellowLog.app.error("Preview audio session setup failed: \((error as NSError).code, privacy: .public)")
                }
            }.value
            guard let self else { return }
            self.isActivatingAudioSession = false
            self.isAudioSessionReady = true
            if self.wantsPlayback { self.startPlayer() }
        }
    }
}

/// `CADisplayLink` retains its target; the proxy keeps the engine releasable.
private final class DisplayLinkProxy: NSObject {
    private weak var engine: AVPreviewPlaybackEngine?
    init(_ engine: AVPreviewPlaybackEngine) { self.engine = engine }
    @objc func tick(_ link: CADisplayLink) {
        MainActor.assumeIsolated { engine?.displayLinkTick(link) }
    }
}
