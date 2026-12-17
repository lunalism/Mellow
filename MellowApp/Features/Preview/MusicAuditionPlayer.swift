import AVFoundation
import Foundation

/// `미리 듣기` in the music picker (ADR-057): one bundled track at a time, from its start, on its own player — never
/// the Project preview, which is paused while the picker is open, so the two never sound together. Auditioning
/// never chooses a track. Stops when the picker closes, the app leaves the foreground, or another track starts.
@Observable
@MainActor
final class MusicAuditionPlayer: NSObject, AVAudioPlayerDelegate {
    /// The track being auditioned, or nil.
    private(set) var trackID: String?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private let resolver: any BundledMusicResolving
    @ObservationIgnored private var generation = 0

    init(resolver: any BundledMusicResolving = BundleMusicResolver()) {
        self.resolver = resolver
    }

    func isAvailable(_ trackID: String) -> Bool { resolver.url(for: trackID) != nil }

    /// Starts `trackID` (stopping any other), or stops it when it is the one playing.
    func toggle(_ trackID: String) {
        if self.trackID == trackID {
            stop()
            return
        }
        stop()
        guard let url = resolver.url(for: trackID) else { return }
        self.trackID = trackID
        generation += 1
        let generation = self.generation
        Task { @MainActor [weak self] in
            // `.playback` (as preview playback): audible with the Ring / Silent switch on; configured off the Main Actor.
            await Task.detached(priority: .userInitiated) {
                let session = AVAudioSession.sharedInstance()
                do {
                    if session.category != .playback { try session.setCategory(.playback, mode: .default) }
                    try session.setActive(true)
                } catch {
                    MellowLog.app.error("Music audition audio session setup failed: \((error as NSError).code, privacy: .public)")
                }
            }.value
            guard let self, self.generation == generation, self.trackID == trackID else { return }
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.delegate = self
                player.prepareToPlay()
                player.play()
                self.player = player
            } catch {
                MellowLog.app.error("Music audition could not start: \((error as NSError).code, privacy: .public)")
                self.trackID = nil
            }
        }
    }

    func stop() {
        generation += 1
        player?.stop()
        player = nil
        trackID = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finished = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let current = self.player, ObjectIdentifier(current) == finished else { return }
            self.player = nil
            self.trackID = nil
        }
    }
}
