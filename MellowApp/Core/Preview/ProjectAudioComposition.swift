import AVFoundation
import Foundation

/// Live audio levels of a preview (ADR-057): applied to a built composition as an `AVAudioMix`, never by rebuilding it.
struct PreviewAudioLevels: Equatable, Sendable {
    /// Original sound volume per Clip (absent = 100 %).
    var clipVolumes: [UUID: Int] = [:]
    /// Background music volume (used only when the composition has music).
    var musicVolume: Int = AudioVolume.musicInitial

    static let unity = PreviewAudioLevels()

    init(clipVolumes: [UUID: Int] = [:], musicVolume: Int = AudioVolume.musicInitial) {
        self.clipVolumes = clipVolumes
        self.musicVolume = musicVolume
    }

    /// The committed levels of a Project's active Clips and its music.
    init(clips: [VlogClip], music: ProjectMusic?) {
        clipVolumes = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, $0.audioVolume) })
        musicVolume = music?.volume ?? AudioVolume.musicInitial
    }
}

/// The audio side of a built composition: which composition tracks carry the Clips' sound and the music layers, and
/// everything the mix needs (segments with Clip peaks, the derived music timeline and its peak).
struct PreviewAudioLayout: Sendable {
    let clipTrackID: CMPersistentTrackID?
    /// Music layers 0 and 1 (empty when no music is laid).
    let musicTrackIDs: [CMPersistentTrackID]
    let segments: [ProjectAudioMixPlan.Segment]
    /// Clips whose media has no audio track (silent for their span).
    let clipsWithoutAudio: Set<UUID>
    let musicTrackID: String?
    let musicTimeline: MusicTimeline?
    let musicPeak: Float
    /// Music was requested but its resource is missing or unreadable: the preview plays without it.
    let isMusicUnavailable: Bool

    static let empty = PreviewAudioLayout(clipTrackID: nil, musicTrackIDs: [], segments: [], clipsWithoutAudio: [],
                                          musicTrackID: nil, musicTimeline: nil, musicPeak: 0, isMusicUnavailable: false)

    func plan(levels: PreviewAudioLevels) -> ProjectAudioMixPlan {
        let music = musicTimeline.map { ProjectAudioMixPlan.Music(timeline: $0, volume: levels.musicVolume, peak: musicPeak) }
        return ProjectAudioMixPlan.make(segments: segments, clipVolumes: levels.clipVolumes, music: music)
    }

    /// The `AVAudioMix` for these levels, or nil when the mix is the unprocessed Clip audio (no music, every Clip at
    /// 100 %): then nothing is applied at all, exactly as before ADR-057.
    func audioMix(levels: PreviewAudioLevels) -> AVAudioMix? {
        let plan = plan(levels: levels)
        guard !(plan.isUnity && musicTrackIDs.isEmpty) else { return nil }
        return makeMix(clipSteps: plan.clipSteps, musicRamps: plan.musicRamps)
    }

    /// The `AVAudioMix` of given Clip steps and per-layer music ramps.
    func makeMix(clipSteps: [ProjectAudioMixPlan.ClipStep], musicRamps: [[AudioGainRamp]]) -> AVAudioMix? {
        var parameters: [AVAudioMixInputParameters] = []
        if let clipTrackID {
            let clip = AVMutableAudioMixInputParameters()
            clip.trackID = clipTrackID
            // Constant ramps, never `setVolume(_:at:)` steps (see `ProjectAudioMixPlan.ClipStep`).
            for step in clipSteps {
                let start = Self.time(step.time), end = Self.time(step.end)
                guard CMTimeCompare(end, start) > 0 else { continue }
                clip.setVolumeRamp(fromStartVolume: step.gain, toEndVolume: step.gain, timeRange: CMTimeRange(start: start, end: end))
            }
            parameters.append(clip)
        }
        for (layer, trackID) in musicTrackIDs.enumerated() {
            let music = AVMutableAudioMixInputParameters()
            music.trackID = trackID
            let ramps = layer < musicRamps.count ? musicRamps[layer] : []
            if ramps.isEmpty { music.setVolume(0, at: .zero) }
            for ramp in ramps {
                let start = Self.time(ramp.start), end = Self.time(ramp.end)
                guard CMTimeCompare(end, start) > 0 else { continue }
                music.setVolumeRamp(fromStartVolume: ramp.from, toEndVolume: ramp.to, timeRange: CMTimeRange(start: start, end: end))
            }
            parameters.append(music)
        }
        let mix = AVMutableAudioMix()
        mix.inputParameters = parameters
        return mix.copy() as? AVAudioMix
    }

    private static func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 48_000) }
}

/// Sample peak of a committed media file's audio (ADR-057 headroom bound). Committed working media never changes,
/// so one measurement per file is kept for the app session. Reading is off the Main Actor.
actor ClipAudioPeakCache {
    static let shared = ClipAudioPeakCache()

    private var peaks: [String: Float] = [:]

    /// The file's whole-audio sample peak (linear, ≥ the trimmed range's); 0 without an audio track; 1 (the
    /// conservative bound) when the audio cannot be read.
    func peak(of url: URL, key: String) async -> Float {
        if let known = peaks[key] { return known }
        let measured = await Self.measure(url)
        peaks[key] = measured
        return measured
    }

    static func measure(_ url: URL) async -> Float {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first else { return 0 }
        do {
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: true,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            guard reader.canAdd(output) else { return 1 }
            reader.add(output)
            guard reader.startReading() else { return 1 }
            var peak: Float = 0
            while let buffer = output.copyNextSampleBuffer() {
                try Task.checkCancellation()
                guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
                let length = CMBlockBufferGetDataLength(block)
                guard length >= MemoryLayout<Float>.size else { continue }
                let count = length / MemoryLayout<Float>.size
                var samples = [Float](repeating: 0, count: count)
                let status = samples.withUnsafeMutableBytes { bytes in
                    CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count * MemoryLayout<Float>.size, destination: bytes.baseAddress!)
                }
                guard status == kCMBlockBufferNoErr else { return 1 }
                for sample in samples { peak = max(peak, abs(sample)) }
            }
            return reader.status == .completed ? peak : 1
        } catch {
            return 1
        }
    }
}
