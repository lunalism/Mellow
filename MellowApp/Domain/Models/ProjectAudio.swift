import Foundation

/// ADR-057 volume percentages (Clip original sound and Project background music): whole percent, 0–100, 1 % steps.
enum AudioVolume {
    static let range = 0...100
    /// A Clip's original sound: unchanged by default (unity gain).
    static let originalDefault = 100
    /// Background music volume when a track is chosen for a Project that had none (owner decision 2026-12-21: 50 %,
    /// was 40 %). Only new choices use it; a saved music volume is never rewritten.
    static let musicInitial = 50

    static func isValid(_ volume: Int) -> Bool { range.contains(volume) }

    static func clamped(_ value: Double) -> Int {
        guard value.isFinite else { return originalDefault }
        return min(max(Int(value.rounded()), range.lowerBound), range.upperBound)
    }

    /// Linear amplitude gain for a volume percentage: the squared ("audio taper") mapping. 100 % is exactly unity, 0 %
    /// exactly silence; 40 % is 0.16 (−15.9 dB), 50 % is 0.25 (−12.0 dB), 70 % is 0.49 (−6.2 dB). Shared by preview
    /// and the future Export (ADR-057).
    static func gain(for volume: Int) -> Float {
        let fraction = Float(min(max(volume, range.lowerBound), range.upperBound)) / 100
        return fraction * fraction
    }
}

/// A Project's background music (ADR-057): one bundled track, identified by its stable catalog ID, and the
/// project-wide music volume. Nil on the Project = no music (the default for new and existing Projects). Only the
/// choice and the volume are stored; fades, repetitions and timing are derived from the Project duration on use.
struct ProjectMusic: Hashable, Sendable {
    let trackID: String
    let volume: Int

    init(trackID: String, volume: Int) throws {
        guard !trackID.isEmpty, trackID.count <= 64,
              trackID.allSatisfy({ $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "-") }) else {
            throw DomainValidationError.invalidMusicTrack
        }
        guard AudioVolume.isValid(volume) else { throw DomainValidationError.invalidAudioVolume }
        self.trackID = trackID
        self.volume = volume
    }
}
