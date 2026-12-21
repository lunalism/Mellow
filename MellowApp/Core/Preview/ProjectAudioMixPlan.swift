import Foundation

/// A linear gain ramp on the Project timeline (seconds). `from == to` is a constant level.
struct AudioGainRamp: Equatable, Sendable {
    let start: Double
    let end: Double
    let from: Float
    let to: Float
}

/// Where the background music sits on the Project timeline (ADR-057), derived on every use from the Project duration
/// and the track length — never stored. Pure, shared by preview and the future Export.
///
/// - The music starts with the Project (track time 0 at Project time 0) and covers the whole Project.
/// - Fades: 1 s in, 2 s out; a Project shorter than 6 s uses duration / 6 in and duration / 3 out.
/// - A Project longer than the track repeats it: each repetition starts `crossfade` (2 s) before the previous one
///   ends, and the two overlap with a linear (equal-gain) crossfade, so the music level never exceeds one track's.
///   A repetition is added only when the track would otherwise end before the Project does; one that the Project
///   ends inside is cut at the Project end (under the fade-out).
/// - Repetitions alternate between two layers (two composition tracks), because overlapping audio cannot share one.
struct MusicTimeline: Equatable, Sendable {
    static let fadeIn = 1.0
    static let fadeOut = 2.0
    static let crossfade = 2.0
    static let shortProjectThreshold = 6.0
    /// Longest single changing ramp handed to AVFoundation. Measured (ADR-057): after a seek INTO a long
    /// `setVolumeRamp`, AVFoundation restarts the ramp from the seek point with a wrong level (up to 0.14 off on a 0→1
    /// fade); pieces of at most 50 ms make a seek land on the exact level, so scrubbing into a fade or crossfade hears
    /// what playing through hears. Constant stretches stay one ramp.
    static let maxChangingRamp = 0.05

    struct Placement: Equatable, Sendable {
        /// 0 or 1: the composition track it plays on.
        let layer: Int
        /// Project time where the track starts (its own time 0).
        let start: Double
        let duration: Double
        var end: Double { start + duration }
    }

    let projectDuration: Double
    let trackDuration: Double
    let fadeInDuration: Double
    let fadeOutDuration: Double
    let placements: [Placement]

    init(projectDuration: Double, trackDuration: Double) {
        let project = projectDuration.isFinite ? max(0, projectDuration) : 0
        let track = trackDuration.isFinite ? max(0, trackDuration) : 0
        self.projectDuration = project
        self.trackDuration = track
        if project < Self.shortProjectThreshold {
            fadeInDuration = project / 6
            fadeOutDuration = project / 3
        } else {
            fadeInDuration = Self.fadeIn
            fadeOutDuration = Self.fadeOut
        }
        guard project > 0, track > 0 else {
            placements = []
            return
        }
        // A track shorter than two crossfades (never in the V1 catalog) still advances.
        let overlap = min(Self.crossfade, track / 2)
        var result: [Placement] = []
        var start = 0.0
        while true {
            let duration = min(track, project - start)
            result.append(Placement(layer: result.count % 2, start: start, duration: duration))
            if start + track >= project { break }
            start += track - overlap
        }
        placements = result
    }

    var repetitionCount: Int { placements.count }

    /// Fade-in × fade-out of the whole music bed at Project time `t` (0…1).
    func bedFade(at t: Double) -> Double {
        guard projectDuration > 0, t >= 0, t <= projectDuration else { return 0 }
        var gain = 1.0
        if fadeInDuration > 0, t < fadeInDuration { gain *= t / fadeInDuration }
        if fadeOutDuration > 0, t > projectDuration - fadeOutDuration { gain *= (projectDuration - t) / fadeOutDuration }
        return min(max(gain, 0), 1)
    }

    /// Relative level (0…1) of placement `index` at Project time `t`: the bed fades times its crossfade weights.
    func envelope(placement index: Int, at t: Double) -> Double {
        guard placements.indices.contains(index) else { return 0 }
        let placement = placements[index]
        guard t >= placement.start, t <= placement.end else { return 0 }
        var gain = bedFade(at: t)
        if index > 0 {
            let previousEnd = placements[index - 1].end
            if t < previousEnd, previousEnd > placement.start {
                gain *= (t - placement.start) / (previousEnd - placement.start)
            }
        }
        if index + 1 < placements.count {
            let nextStart = placements[index + 1].start
            if t > nextStart, placement.end > nextStart {
                gain *= (placement.end - t) / (placement.end - nextStart)
            }
        }
        return min(max(gain, 0), 1)
    }

    /// Level of one layer at `t` (its placements never overlap each other).
    func layerLevel(_ layer: Int, at t: Double) -> Double {
        placements.indices.filter { placements[$0].layer == layer }.reduce(0) { $0 + envelope(placement: $1, at: t) }
    }

    /// The layer's level over the whole Project as contiguous linear ramps from 0 to the Project end, scaled by
    /// `gain`. Breakpoints are every fade and placement boundary; an interval where two factors change at once (a
    /// crossfade under the fade-out) is subdivided until linear interpolation is within 0.0001 of the exact level.
    func ramps(layer: Int, gain: Float) -> [AudioGainRamp] {
        guard projectDuration > 0, placements.contains(where: { $0.layer == layer }) else { return [] }
        var points: Set<Double> = [0, projectDuration, fadeInDuration, projectDuration - fadeOutDuration]
        for placement in placements {
            points.insert(placement.start)
            points.insert(placement.end)
        }
        let sorted = points.filter { $0 >= 0 && $0 <= projectDuration }.sorted()
        var ramps: [AudioGainRamp] = []
        let level = { (t: Double) in self.layerLevel(layer, at: t) }
        func emit(_ a: Double, _ b: Double, depth: Int) {
            guard b - a > 1e-6 else { return }
            let mid = (a + b) / 2
            if depth < 12, b - a > 0.01, abs(level(mid) - (level(a) + level(b)) / 2) > 1e-4 {
                emit(a, mid, depth: depth + 1)
                emit(mid, b, depth: depth + 1)
                return
            }
            let from = level(a), to = level(b)
            guard from != to, b - a > Self.maxChangingRamp else {
                ramps.append(AudioGainRamp(start: a, end: b, from: Float(from) * gain, to: Float(to) * gain))
                return
            }
            // A linear stretch: equal pieces of at most `maxChangingRamp`, each evaluated exactly at its ends.
            let count = Int((b - a) / Self.maxChangingRamp) + 1
            for index in 0..<count {
                let start = a + (b - a) * Double(index) / Double(count)
                let end = index == count - 1 ? b : a + (b - a) * Double(index + 1) / Double(count)
                ramps.append(AudioGainRamp(start: start, end: end, from: Float(level(start)) * gain, to: Float(level(end)) * gain))
            }
        }
        for (a, b) in zip(sorted, sorted.dropFirst()) {
            // Evaluate just inside the interval at its ends, so a placement edge belongs to the interval it bounds.
            emit(a, b, depth: 0)
        }
        return ramps
    }
}

/// ADR-057 Revision 3 (2026-12-21): the original sound (the Clips' audio track) fades out once, at the end of the
/// whole Project, over `duration = min(0.3 s, projectDuration / 3)` — a continuous linear envelope from the committed
/// level to 0 at the Project end. Pure, derived from the Project duration on every use, shared by preview and Export.
///
/// - The window lies on the Project timeline, not on a Clip: a final Clip shorter than the window (trim minimum 0.1 s)
///   lets it reach into the previous Clip(s), with the envelope continuous across the cut (each Clip keeps its own
///   committed level as the factor it multiplies).
/// - No fade-in and no fade at ordinary Clip boundaries: before the window every Clip plays at its constant level.
/// - Inside the window the envelope is handed to AVFoundation as linear pieces of at most
///   `MusicTimeline.maxChangingRamp`, split at every Clip boundary, so a seek into it lands on the exact level.
/// - `현재 클립 반복` does not change it: repeating the final Clip hears its last part of the window fade on every
///   loop, exactly as playing through does.
struct SourceEndFade: Equatable, Sendable {
    static let maximumDuration = 0.3

    let projectDuration: Double
    let duration: Double

    init(projectDuration: Double) {
        let project = projectDuration.isFinite ? max(0, projectDuration) : 0
        self.projectDuration = project
        duration = min(Self.maximumDuration, project / 3)
    }

    /// Project time where the fade begins.
    var start: Double { projectDuration - duration }

    /// The fade factor (0…1) at Project time `t`: 1 before the window, falling linearly to 0 at the Project end.
    func factor(at t: Double) -> Double {
        guard duration > 0 else { return 1 }
        if t <= start { return 1 }
        if t >= projectDuration { return 0 }
        return min(max((projectDuration - t) / duration, 0), 1)
    }

    /// Contiguous ramps over `spans` (sorted, non-overlapping Project-time spans, one per Clip) of `gains[i] ×
    /// factor`: one constant ramp for the part of a span before the window, then equal linear pieces of at most
    /// `MusicTimeline.maxChangingRamp` inside it, each evaluated exactly at its ends. Preview (unit gains on the live
    /// envelope) and the committed mix use the same split, so their ramps line up one for one.
    func ramps(spans: [(start: Double, end: Double)], gains: [Float]) -> [AudioGainRamp] {
        var ramps: [AudioGainRamp] = []
        for (span, gain) in zip(spans, gains) {
            let a = max(0, span.start), b = min(projectDuration, span.end)
            guard b - a > 1e-9 else { continue }
            let split = min(max(a, start), b)
            if split - a > 1e-9 {
                ramps.append(AudioGainRamp(start: a, end: split, from: gain, to: gain))
            }
            let length = b - split
            guard length > 1e-9 else { continue }
            let count = max(1, Int((length / MusicTimeline.maxChangingRamp - 1e-9).rounded(.up)))
            for index in 0..<count {
                let pieceStart = split + length * Double(index) / Double(count)
                let pieceEnd = index == count - 1 ? b : split + length * Double(index + 1) / Double(count)
                ramps.append(AudioGainRamp(start: pieceStart, end: pieceEnd,
                                           from: gain * Float(factor(at: pieceStart)), to: gain * Float(factor(at: pieceEnd))))
            }
        }
        return ramps
    }
}

/// The audio levels of one Project mix (ADR-057), pure and shared by preview and the future Export:
/// each Clip's original sound gain (a step at its segment start) and the background music ramps per layer.
///
/// Headroom: with music audible, the worst case is a Clip's own sample peak coinciding with the music's peak. When
/// that sum would exceed full scale (`ceiling`), the whole mix (every Clip and the music) is scaled by one constant
/// factor so it cannot — the balance the person chose is kept and no level jumps at a cut. With no music (or music
/// at 0 %) nothing is attenuated: a Clip at 100 % plays at exactly unity gain.
struct ProjectAudioMixPlan: Equatable, Sendable {
    struct Segment: Equatable, Sendable {
        let clipID: UUID
        let start: Double
        let duration: Double
        /// Sample peak (linear) of the Clip's audio; 0 = no audio track.
        let peak: Float
    }

    /// A Clip's constant original-sound gain over its whole segment. Applied as a constant ramp over [time, end]:
    /// successive `setVolume(_:at:)` points are interpolated by AVFoundation (measured: a 100 % Clip followed by a
    /// 40 % one played at 0.58 halfway through the first), so a step would bleed into the neighbouring Clip.
    struct ClipStep: Equatable, Sendable {
        let time: Double
        let end: Double
        let gain: Float
    }

    struct Music: Equatable, Sendable {
        let timeline: MusicTimeline
        let volume: Int
        /// Decoded peak (linear) of the music track.
        let peak: Float
    }

    /// Full scale: the summed mix never exceeds it.
    static let ceiling: Float = 1.0

    /// Each Clip's constant committed level (gain × headroom), one per segment: the live taps' targets.
    let clipSteps: [ClipStep]
    /// The original-sound track's committed envelope: `clipSteps` × the ADR-057 Revision 3 end fade (`SourceEndFade`),
    /// contiguous over the Project. Empty without segments.
    let clipRamps: [AudioGainRamp]
    /// The end fade the plan applies (nil when the timeline is not a whole Project, e.g. the Trim screen).
    let endFade: SourceEndFade?
    /// Per music layer (0, 1): contiguous ramps over the Project, already scaled by music gain and headroom.
    let musicRamps: [[AudioGainRamp]]
    /// 1 = no attenuation.
    let headroom: Float
    let musicGain: Float

    /// True when the mix is exactly the unprocessed Clip audio (no music layer, every Clip ramp at unity). Since ADR-057
    /// Revision 3 a whole-Project plan with Clip segments is never unity: the end fade always applies.
    var isUnity: Bool { musicRamps.allSatisfy(\.isEmpty) && clipRamps.allSatisfy { $0.from == 1 && $0.to == 1 } }

    /// `endFade`: the timeline is a whole Project (Editor Full Vlog Preview, Export), so the original sound fades out at
    /// its end (ADR-057 Revision 3). False only for a timeline that is not the Project (the Trim screen's single Clip,
    /// the blocked-mode single Clip).
    static func make(segments: [Segment], clipVolumes: [UUID: Int], music: Music?, endFade: Bool = true) -> ProjectAudioMixPlan {
        let clipGain = { (id: UUID) in AudioVolume.gain(for: clipVolumes[id] ?? AudioVolume.originalDefault) }
        let musicGain = music.map { AudioVolume.gain(for: $0.volume) } ?? 0
        let musicPeak = musicGain * (music?.peak ?? 0)
        var headroom: Float = 1
        if musicPeak > 0 {
            let worst = segments.map { $0.peak * clipGain($0.clipID) }.max().map { $0 + musicPeak } ?? musicPeak
            if worst > ceiling { headroom = ceiling / worst }
        }
        let steps = segments.map { ClipStep(time: $0.start, end: $0.start + $0.duration, gain: clipGain($0.clipID) * headroom) }
        let fade = endFade ? SourceEndFade(projectDuration: segments.map { $0.start + $0.duration }.max() ?? 0) : nil
        let clipRamps = fade?.ramps(spans: steps.map { ($0.time, $0.end) }, gains: steps.map(\.gain))
            ?? steps.filter { $0.end > $0.time }.map { AudioGainRamp(start: $0.time, end: $0.end, from: $0.gain, to: $0.gain) }
        let ramps: [[AudioGainRamp]]
        if let music {
            ramps = (0..<2).map { music.timeline.ramps(layer: $0, gain: musicGain * headroom) }
        } else {
            ramps = []
        }
        return ProjectAudioMixPlan(clipSteps: steps, clipRamps: clipRamps, endFade: fade, musicRamps: ramps,
                                   headroom: headroom, musicGain: musicGain)
    }

    /// The original-sound gain at Project time `t` (test and Export use): the Clip's committed level × the end fade.
    func clipLevel(at t: Double) -> Float {
        guard let ramp = clipRamps.last(where: { t >= $0.start && t <= $0.end }) else { return 0 }
        let span = ramp.end - ramp.start
        let fraction = span > 0 ? Float((t - ramp.start) / span) : 0
        return ramp.from + (ramp.to - ramp.from) * fraction
    }

    /// The music level (0…1 of full track level) at Project time `t`, summed over layers (test and Export use).
    func musicLevel(at t: Double) -> Float {
        musicRamps.reduce(0) { total, ramps in
            guard let ramp = ramps.first(where: { t >= $0.start && t <= $0.end }) else { return total }
            let span = ramp.end - ramp.start
            let fraction = span > 0 ? Float((t - ramp.start) / span) : 0
            return total + ramp.from + (ramp.to - ramp.from) * fraction
        }
    }
}
