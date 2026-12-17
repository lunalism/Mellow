import Foundation

/// One bundled background music track (ADR-057). The ID is stable and independent of the title and of any file
/// name; the resource is `BundledMusic/<id>.m4a` (AAC-LC, 48 kHz stereo, full length, prepared outside Git by
/// `Tools/prepare-bundled-music.sh`).
struct BundledMusicTrack: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    /// Exact length in 48 kHz sample frames, as AVFoundation reads the prepared file (gapless metadata honoured).
    let frameCount: Int64
    /// Highest decoded sample / true peak of the prepared file in dBFS, plus 0.3 dB decoder margin (measured
    /// 2026-12-17). Used only by the mix headroom bound.
    let peakDecibels: Float

    static let sampleRate: Int32 = 48_000

    var durationSeconds: Double { Double(frameCount) / Double(Self.sampleRate) }
    var duration: MediaTime { (try? MediaTime(value: frameCount, timescale: Self.sampleRate)) ?? .zero }
    var peakAmplitude: Float { powf(10, peakDecibels / 20) }

    /// Picker duration text in whole seconds, rounded down like a music player (63.92 s → `1:03`).
    var durationText: String {
        let total = Int(durationSeconds.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// The V1 catalog: ten bundled tracks in the owner-approved order. No user import, no download.
enum BundledMusicCatalog {
    static let resourceFolder = "BundledMusic"

    static let tracks: [BundledMusicTrack] = [
        BundledMusicTrack(id: "a-little-moment", title: "A Little Moment", frameCount: 3_068_160, peakDecibels: -3.8),
        BundledMusicTrack(id: "morning-light", title: "Morning Light", frameCount: 3_377_280, peakDecibels: -3.66),
        BundledMusicTrack(id: "little-steps", title: "Little Steps", frameCount: 3_868_800, peakDecibels: -2.99),
        BundledMusicTrack(id: "home-again", title: "Home Again", frameCount: 4_197_120, peakDecibels: -5.2),
        BundledMusicTrack(id: "sunday-walk", title: "Sunday Walk", frameCount: 4_204_800, peakDecibels: -4.6),
        BundledMusicTrack(id: "where-the-sky-ends", title: "Where the Sky Ends", frameCount: 4_300_800, peakDecibels: -4.4),
        BundledMusicTrack(id: "first-train", title: "First Train", frameCount: 5_074_560, peakDecibels: -3.9),
        BundledMusicTrack(id: "slow-morning", title: "Slow Morning", frameCount: 5_278_080, peakDecibels: -2.7),
        BundledMusicTrack(id: "window-seat", title: "Window Seat", frameCount: 5_520_000, peakDecibels: -4.3),
        BundledMusicTrack(id: "table-for-two", title: "Table for Two", frameCount: 6_220_800, peakDecibels: -3.5),
    ]

    static func track(id: String) -> BundledMusicTrack? { tracks.first { $0.id == id } }
}

/// Where a bundled track's audio file is. Read-only; the bundle is never written.
protocol BundledMusicResolving: Sendable {
    func url(for trackID: String) -> URL?
}

/// The app bundle's `BundledMusic` folder. A missing file (assets not prepared, or an unknown ID) is nil: the
/// track is unavailable and the preview plays without music.
struct BundleMusicResolver: BundledMusicResolving {
    func url(for trackID: String) -> URL? {
        guard BundledMusicCatalog.track(id: trackID) != nil else { return nil }
        return Bundle.main.url(forResource: trackID, withExtension: "m4a", subdirectory: BundledMusicCatalog.resourceFolder)
    }
}
