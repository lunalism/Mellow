import Foundation

/// Phase 4 direct-capture rules and tunables in one place (ADR-029 / ADR-033).
enum RecordingPolicy {
    /// Strict product minimum: sub-second captures are discarded, never rounded up.
    static let minimumDuration: TimeInterval = 1.0
    /// Highest user-visible maximum preset.
    static let absoluteMaximumDuration: TimeInterval = 5.0
    /// One nominal frame at the 30 fps capture profile. Exists only to absorb AVFoundation
    /// timestamp/encoder quantization at the maximum-duration stop; never exposed to UI.
    static let upperDurationTolerance: TimeInterval = 1.0 / 30.0
    /// ADR-029 / ADR-033 amendment (2026-12-23): presets are nominal durations. On device,
    /// AVCaptureMovieFileOutput finishes 0.06–0.11 s below its cap for short presets, so a 1.0 s cap
    /// can never reach the strict 1.0 s minimum. Only the 1 s preset records with this cap and accepts
    /// 1.0–1.2 s inclusive; the 2–4 s presets keep `selected maximum + upperDurationTolerance`.
    static let oneSecondPresetCap: TimeInterval = 1.2
    /// Same amendment: the 5 s preset records with a 5.1 s cap (measured finish −0.01…+0.03 s around the cap) so an
    /// automatic stop lands at about 5.1 s, never below the displayed 5 s; it accepts 1.0 s up to the shared clip ceiling.
    static let fiveSecondPresetCap: TimeInterval = 5.1
    /// The shared clip ceiling (ADR-029, 5.2 s): no recording longer than this is ever kept.
    static let clipMaximumDuration: TimeInterval = ClipPolicy.maximumDuration.seconds
    /// Conservative V1 storage gate before any staging media is created.
    static let minimumUsableStorageBytes: Int64 = 200 * 1_024 * 1_024

    enum DurationVerdict: Equatable { case valid, tooShort, tooLong }

    /// The `maxRecordedDuration` requested for a selected preset: 1.2 s for 1 s, 5.1 s for 5 s, the preset otherwise.
    static func recordingCap(selectedMaximum: TimeInterval) -> TimeInterval {
        switch selectedMaximum {
        case 1: oneSecondPresetCap
        case absoluteMaximumDuration: fiveSecondPresetCap
        default: selectedMaximum
        }
    }

    /// Judges a finalized clip's actual media duration against the selected maximum.
    static func judge(duration: TimeInterval, selectedMaximum: TimeInterval) -> DurationVerdict {
        guard duration.isFinite, duration >= minimumDuration else { return .tooShort }
        if selectedMaximum == 1 { return duration <= oneSecondPresetCap ? .valid : .tooLong }
        if selectedMaximum >= absoluteMaximumDuration { return duration <= clipMaximumDuration ? .valid : .tooLong }
        let ceiling = min(selectedMaximum, absoluteMaximumDuration) + upperDurationTolerance
        return duration <= ceiling ? .valid : .tooLong
    }

    static func hasSufficientStorage(usableBytes: Int64) -> Bool {
        usableBytes >= minimumUsableStorageBytes
    }
}
