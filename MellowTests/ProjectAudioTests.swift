import AVFoundation
import CoreData
import SwiftData
import XCTest
@testable import Mellow

// ADR-057 V1 audio: per-Clip original sound volume and one bundled background music track per Project — the pure
// gain / timing model shared with the future Export, persistence compatibility, the one-transaction Sound draft,
// rendered mixes (gains, fades, crossfades, headroom) and the preview's live mix and repeat.

// MARK: - Gain, timing and mix plan (pure)

final class ProjectAudioMixPlanTests: XCTestCase {
    func testGainMappingIsExactAtTheEndsAndMonotonic() {
        XCTAssertEqual(AudioVolume.gain(for: 100), 1, "100 % is exactly unity")
        XCTAssertEqual(AudioVolume.gain(for: 0), 0, "0 % is exactly silence")
        XCTAssertEqual(AudioVolume.gain(for: 40), 0.16, accuracy: 1e-6)
        XCTAssertEqual(AudioVolume.gain(for: 50), 0.25, accuracy: 1e-6)
        XCTAssertEqual(AudioVolume.gain(for: 140), 1, "out of range is clamped")
        var previous: Float = -1
        for volume in 0...100 {
            let gain = AudioVolume.gain(for: volume)
            XCTAssertGreaterThan(gain, previous)
            previous = gain
        }
        XCTAssertEqual(AudioVolume.clamped(39.6), 40)
        XCTAssertEqual(AudioVolume.clamped(-3), 0)
        XCTAssertEqual(AudioVolume.clamped(.nan), 100)
        XCTAssertEqual(AudioVolume.originalDefault, 100)
        XCTAssertEqual(AudioVolume.musicInitial, 50)
    }

    func testVolumeAndTrackValidation() throws {
        XCTAssertNoThrow(try ProjectMusic(trackID: "where-the-sky-ends", volume: 0))
        XCTAssertNoThrow(try ProjectMusic(trackID: "a-little-moment", volume: 100))
        for bad in ["", "Morning", "a b", "../x", "트랙", String(repeating: "a", count: 65)] {
            XCTAssertThrowsError(try ProjectMusic(trackID: bad, volume: 40), bad)
        }
        XCTAssertThrowsError(try ProjectMusic(trackID: "a-little-moment", volume: 101))
        XCTAssertThrowsError(try ProjectMusic(trackID: "a-little-moment", volume: -1))
        let clip = try VlogClip(projectID: UUID(), sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("p/a.mov"),
                                sourceDuration: try MediaTime(value: 600, timescale: 600), trimDuration: try MediaTime(value: 600, timescale: 600),
                                sortOrder: 0)
        XCTAssertEqual(clip.audioVolume, 100, "a new Clip plays its original sound unchanged")
        XCTAssertEqual(try clip.withAudioVolume(0).audioVolume, 0)
        XCTAssertThrowsError(try clip.withAudioVolume(101))
    }

    func testCatalogHasTheTenApprovedTracksWithStableIDsAndExactDurations() {
        let tracks = BundledMusicCatalog.tracks
        XCTAssertEqual(tracks.map(\.id), ["a-little-moment", "morning-light", "little-steps", "home-again", "sunday-walk",
                                          "where-the-sky-ends", "first-train", "slow-morning", "window-seat", "table-for-two"])
        XCTAssertEqual(Set(tracks.map(\.id)).count, 10)
        XCTAssertTrue(tracks.allSatisfy { $0.durationSeconds >= 60 }, "every track covers a minute")
        XCTAssertEqual(tracks[0].durationText, "1:03", "63.92 s: whole seconds, never more music than there is")
        XCTAssertEqual(tracks[9].durationText, "2:09", "129.6 s")
        XCTAssertTrue(tracks.allSatisfy { $0.peakAmplitude > 0.4 && $0.peakAmplitude < 1 })
        for track in tracks { XCTAssertNoThrow(try ProjectMusic(trackID: track.id, volume: 40)) }
    }

    // MARK: Timeline

    func testStandardAndShortProjectFades() {
        let standard = MusicTimeline(projectDuration: 32.462, trackDuration: 63.92)
        XCTAssertEqual(standard.fadeInDuration, 1)
        XCTAssertEqual(standard.fadeOutDuration, 2)
        XCTAssertEqual(standard.bedFade(at: 0), 0)
        XCTAssertEqual(standard.bedFade(at: 0.5), 0.5, accuracy: 1e-9)
        XCTAssertEqual(standard.bedFade(at: 1), 1)
        XCTAssertEqual(standard.bedFade(at: 20), 1)
        XCTAssertEqual(standard.bedFade(at: 31.462), 0.5, accuracy: 1e-9)
        XCTAssertEqual(standard.bedFade(at: 32.462), 0)

        for duration in [0.4, 1.0, 3.0, 5.999] {
            let short = MusicTimeline(projectDuration: duration, trackDuration: 63.92)
            XCTAssertEqual(short.fadeInDuration, duration / 6, accuracy: 1e-12)
            XCTAssertEqual(short.fadeOutDuration, duration / 3, accuracy: 1e-12)
            XCTAssertEqual(short.bedFade(at: duration / 2), 1, accuracy: 1e-9, "the middle half plays at full level")
            XCTAssertEqual(short.placements.count, 1)
        }
        let six = MusicTimeline(projectDuration: 6, trackDuration: 63.92)
        XCTAssertEqual(six.fadeInDuration, 1)
        XCTAssertEqual(six.fadeOutDuration, 2)
        XCTAssertTrue(MusicTimeline(projectDuration: 0, trackDuration: 60).placements.isEmpty)
        XCTAssertTrue(MusicTimeline(projectDuration: 10, trackDuration: 0).placements.isEmpty)
    }

    func testProjectsShorterEqualAndLongerThanTheTrack() {
        let shorter = MusicTimeline(projectDuration: 30, trackDuration: 60)
        XCTAssertEqual(shorter.placements, [.init(layer: 0, start: 0, duration: 30)], "cut at the Project end, never looped")
        let equal = MusicTimeline(projectDuration: 60, trackDuration: 60)
        XCTAssertEqual(equal.placements, [.init(layer: 0, start: 0, duration: 60)])
        let longer = MusicTimeline(projectDuration: 61, trackDuration: 60)
        XCTAssertEqual(longer.placements, [.init(layer: 0, start: 0, duration: 60), .init(layer: 1, start: 58, duration: 3)],
                       "a repetition starts 2 s before the track ends")
        // Several repetitions alternate layers, each 58 s after the last, the last cut at the Project end.
        let long = MusicTimeline(projectDuration: 250, trackDuration: 60)
        XCTAssertEqual(long.repetitionCount, 5)
        for (index, placement) in long.placements.enumerated() {
            XCTAssertEqual(placement.layer, index % 2)
            XCTAssertEqual(placement.start, Double(index) * 58, accuracy: 1e-9)
        }
        XCTAssertEqual(long.placements.last?.end ?? 0, 250, accuracy: 1e-9)
        XCTAssertTrue(long.placements.dropLast().allSatisfy { $0.duration == 60 })
    }

    func testCrossfadeWeightsAlwaysSumToTheBedLevel() {
        let timeline = MusicTimeline(projectDuration: 125, trackDuration: 60)
        for step in 0...12_500 {
            let t = Double(step) / 100
            let total = timeline.placements.indices.reduce(0) { $0 + timeline.envelope(placement: $1, at: t) }
            XCTAssertEqual(total, timeline.bedFade(at: t), accuracy: 1e-9, "t = \(t)")
        }
        // Inside the first crossfade the outgoing repetition falls as the incoming one rises.
        XCTAssertEqual(timeline.envelope(placement: 0, at: 59), 0.5, accuracy: 1e-9)
        XCTAssertEqual(timeline.envelope(placement: 1, at: 59), 0.5, accuracy: 1e-9)
    }

    /// The ramps handed to AVFoundation reproduce the exact level everywhere, including a crossfade under the fade-out
    /// (two changing factors), so seeking anywhere hears the same level as playing through.
    func testRampsAreContiguousAndMatchTheExactLevelEverywhere() {
        for (project, track) in [(59.0, 58.0), (125.0, 60.0), (3.0, 63.92), (61.0, 60.0)] {
            let timeline = MusicTimeline(projectDuration: project, trackDuration: track)
            let plan = ProjectAudioMixPlan.make(segments: [], clipVolumes: [:],
                                                music: .init(timeline: timeline, volume: 100, peak: 0.5))
            for layer in 0..<2 {
                let ramps = plan.musicRamps[layer]
                guard timeline.placements.contains(where: { $0.layer == layer }) else {
                    XCTAssertTrue(ramps.isEmpty)
                    continue
                }
                XCTAssertEqual(ramps.first?.start, 0)
                XCTAssertEqual(ramps.last?.end ?? 0, project, accuracy: 1e-9)
                for (a, b) in zip(ramps, ramps.dropFirst()) {
                    XCTAssertEqual(a.end, b.start, accuracy: 1e-12, "contiguous")
                }
                for ramp in ramps where ramp.from != ramp.to {
                    XCTAssertLessThanOrEqual(ramp.end - ramp.start, MusicTimeline.maxChangingRamp + 1e-9, "seek-safe pieces")
                }
            }
            for step in 0...4000 {
                let t = project * Double(step) / 4000
                let exact = timeline.layerLevel(0, at: t) + timeline.layerLevel(1, at: t)
                XCTAssertEqual(Double(plan.musicLevel(at: t)), exact, accuracy: 2e-3, "\(project)/\(track) at \(t)")
            }
        }
    }

    // MARK: Mix plan

    private let a = UUID(), b = UUID()

    private func segments(peakA: Float, peakB: Float) -> [ProjectAudioMixPlan.Segment] {
        [.init(clipID: a, start: 0, duration: 3, peak: peakA), .init(clipID: b, start: 3, duration: 4, peak: peakB)]
    }

    func testWithoutMusicNothingIsAttenuated() {
        let unity = ProjectAudioMixPlan.make(segments: segments(peakA: 0.99, peakB: 0.99), clipVolumes: [:], music: nil)
        XCTAssertFalse(unity.isUnity, "ADR-057 Revision 3: a whole Project's original sound always fades out at the end")
        XCTAssertEqual(unity.clipLevel(at: 6.5), 1, "but nothing is attenuated before the end fade")
        let notProject = ProjectAudioMixPlan.make(segments: segments(peakA: 0.99, peakB: 0.99), clipVolumes: [:], music: nil, endFade: false)
        XCTAssertTrue(notProject.isUnity, "a timeline that is not the Project (Trim) at 100 % stays unprocessed")
        XCTAssertNil(notProject.endFade)
        XCTAssertEqual(unity.headroom, 1)
        XCTAssertEqual(unity.clipSteps.map(\.gain), [1, 1])
        XCTAssertEqual(unity.clipSteps.map(\.time), [0, 3])
        let edited = ProjectAudioMixPlan.make(segments: segments(peakA: 0.99, peakB: 0.99), clipVolumes: [a: 0, b: 40], music: nil)
        XCTAssertFalse(edited.isUnity)
        XCTAssertEqual(edited.clipSteps[0].gain, 0)
        XCTAssertEqual(edited.clipSteps[1].gain, 0.16, accuracy: 1e-6)
        XCTAssertEqual(edited.clipSteps.map(\.end), [3, 7], "each gain spans its whole segment")
        XCTAssertEqual(edited.headroom, 1)
    }

    func testHeadroomScalesTheWholeMixOnlyWhenTheSumCouldClip() {
        let timeline = MusicTimeline(projectDuration: 7, trackDuration: 63.92)
        // Loud Clip + full music: the worst-case sum 0.9 + 0.65 is brought to full scale by one factor.
        let loud = ProjectAudioMixPlan.make(segments: segments(peakA: 0.9, peakB: 0.3), clipVolumes: [:],
                                            music: .init(timeline: timeline, volume: 100, peak: 0.65))
        XCTAssertEqual(loud.headroom, 1 / 1.55, accuracy: 1e-6)
        XCTAssertEqual(loud.clipSteps.map(\.gain)[0], 1 / 1.55, accuracy: 1e-6, "the balance is kept: Clips scaled alike")
        XCTAssertEqual(loud.musicLevel(at: 3.5), 1 / 1.55, accuracy: 1e-4)
        XCTAssertLessThanOrEqual(0.9 * loud.clipSteps[0].gain + 0.65 * loud.musicLevel(at: 3.5), 1.0001)
        // The default 40 % music over a typical Clip needs no attenuation.
        let typical = ProjectAudioMixPlan.make(segments: segments(peakA: 0.5, peakB: 0.2), clipVolumes: [:],
                                               music: .init(timeline: timeline, volume: 40, peak: 0.65))
        XCTAssertEqual(typical.headroom, 1)
        XCTAssertEqual(typical.musicGain, 0.16, accuracy: 1e-6)
        // Music at 0 % never attenuates the Clips.
        let silent = ProjectAudioMixPlan.make(segments: segments(peakA: 0.99, peakB: 0.99), clipVolumes: [:],
                                              music: .init(timeline: timeline, volume: 0, peak: 0.65))
        XCTAssertEqual(silent.headroom, 1)
        XCTAssertEqual(silent.musicLevel(at: 3.5), 0)
        // Lowering a Clip lowers its share of the worst case.
        let lowered = ProjectAudioMixPlan.make(segments: segments(peakA: 0.9, peakB: 0.3), clipVolumes: [a: 50],
                                               music: .init(timeline: timeline, volume: 100, peak: 0.65))
        XCTAssertEqual(lowered.headroom, 1, "0.25 × 0.9 and 0.3 both leave room for 0.65")
    }
    // MARK: Project end fade of the original sound (ADR-057 Revision 3)

    /// Segments of the given durations, back to back, with fresh Clip IDs.
    private func backToBack(_ durations: [Double]) -> [ProjectAudioMixPlan.Segment] {
        var start = 0.0
        return durations.map { duration in
            defer { start += duration }
            return ProjectAudioMixPlan.Segment(clipID: UUID(), start: start, duration: duration, peak: 0.5)
        }
    }

    private func changing(_ ramps: [AudioGainRamp]) -> [AudioGainRamp] { ramps.filter { $0.from != $0.to } }

    func testEndFadeLengthIsAtMostThreeTenthsAndAThirdOfTheProject() {
        XCTAssertEqual(SourceEndFade(projectDuration: 7).duration, 0.3, accuracy: 1e-12, "long Project")
        XCTAssertEqual(SourceEndFade(projectDuration: 7).start, 6.7, accuracy: 1e-12)
        XCTAssertEqual(SourceEndFade(projectDuration: 0.9).duration, 0.3, accuracy: 1e-12, "0.9 s: exactly a third")
        XCTAssertEqual(SourceEndFade(projectDuration: 0.2).duration, 0.2 / 3, accuracy: 1e-12, "0.2 s: a third")
        XCTAssertEqual(SourceEndFade(projectDuration: 0).duration, 0)
        XCTAssertEqual(SourceEndFade(projectDuration: .nan).duration, 0)
        let fade = SourceEndFade(projectDuration: 7)
        XCTAssertEqual(fade.factor(at: 6.7), 1)
        XCTAssertEqual(fade.factor(at: 6.85), 0.5, accuracy: 1e-9)
        XCTAssertEqual(fade.factor(at: 7), 0)
    }

    func testOnlyTheProjectEndChangesInPiecesOfAtMost50ms() {
        let plan = ProjectAudioMixPlan.make(segments: backToBack([3, 4]), clipVolumes: [:], music: nil)
        let ramps = plan.clipRamps
        XCTAssertEqual(ramps.first?.start, 0)
        XCTAssertEqual(try XCTUnwrap(ramps.last).end, 7, accuracy: 1e-12)
        for (a, b) in zip(ramps, ramps.dropFirst()) { XCTAssertEqual(a.end, b.start, accuracy: 1e-12, "contiguous") }
        // Before the window: exactly one constant unit ramp per Clip, no fade-in and nothing at the cut at 3 s.
        let before = ramps.filter { $0.end <= 6.7 + 1e-9 }
        XCTAssertEqual(before.map(\.start), [0, 3])
        XCTAssertEqual(before.last?.end ?? 0, 6.7, accuracy: 1e-9)
        XCTAssertTrue(before.allSatisfy { $0.from == 1 && $0.to == 1 })
        let fade = changing(ramps)
        XCTAssertEqual(fade.count, 6, "0.3 s in 50 ms pieces")
        XCTAssertEqual(fade.first?.start ?? 0, 6.7, accuracy: 1e-9)
        XCTAssertTrue(fade.allSatisfy { $0.end - $0.start <= MusicTimeline.maxChangingRamp + 1e-9 })
        XCTAssertEqual(fade.first?.from, 1)
        XCTAssertEqual(fade.last?.to, 0)
        for t in stride(from: 6.7, through: 7, by: 0.01) {
            XCTAssertEqual(Double(plan.clipLevel(at: t)), (7 - t) / 0.3, accuracy: 1e-5, "linear at \(t)")
        }
        XCTAssertNotNil(plan.endFade)
    }

    /// A final Clip shorter than the window (trim minimum 0.1 s): the window reaches into the previous Clips and the
    /// envelope is continuous across every cut inside it; each Clip keeps its own level as the factor's multiplier.
    func testAShortFinalClipExtendsTheWindowWithAContinuousEnvelope() {
        let segments = backToBack([4.7, 0.1, 0.1, 0.1])
        let plan = ProjectAudioMixPlan.make(segments: segments, clipVolumes: [:], music: nil)
        XCTAssertEqual(plan.endFade?.duration ?? 0, 0.3, accuracy: 1e-12)
        for cut in [4.8, 4.9] {
            let left = plan.clipRamps.first { abs($0.end - cut) < 1e-9 }
            let right = plan.clipRamps.first { abs($0.start - cut) < 1e-9 }
            XCTAssertEqual(try XCTUnwrap(left).to, try XCTUnwrap(right).from, accuracy: 1e-6, "continuous at \(cut)")
        }
        XCTAssertTrue(changing(plan.clipRamps).allSatisfy { $0.end - $0.start <= MusicTimeline.maxChangingRamp + 1e-9 })
        XCTAssertEqual(changing(plan.clipRamps).first?.start ?? 0, 4.7, accuracy: 1e-9, "the window starts inside the first Clip's end")

        // 100 % then a 40 % 0.2 s final Clip: the fade factor is continuous, the Clip level steps as it always does.
        let pair = backToBack([2, 0.2])
        let mixed = ProjectAudioMixPlan.make(segments: pair, clipVolumes: [pair[1].clipID: 40], music: nil)
        XCTAssertEqual(mixed.endFade?.duration ?? 0, 0.3, accuracy: 1e-12)
        let before = mixed.clipLevel(at: 2 - 1e-7), after = mixed.clipLevel(at: 2)
        XCTAssertEqual(before, 2.0 / 3, accuracy: 1e-4)
        XCTAssertEqual(after / 0.16, before, accuracy: 1e-4, "same fade factor on both sides of the cut")
        XCTAssertEqual(mixed.clipLevel(at: 2.2), 0)

        // A 0.2 s Project: F = 0.2 / 3, still linear to 0.
        let tiny = ProjectAudioMixPlan.make(segments: backToBack([0.2]), clipVolumes: [:], music: nil)
        XCTAssertEqual(tiny.clipLevel(at: 0.2 - 0.1 / 3), 0.5, accuracy: 1e-4)
        XCTAssertEqual(changing(tiny.clipRamps).count, 2)
    }

    func testSilentOrZeroFinalClipAndNoClipsChangeNothing() {
        let pair = backToBack([2, 1])
        let zero = ProjectAudioMixPlan.make(segments: pair, clipVolumes: [pair[1].clipID: 0], music: nil)
        let last = zero.clipRamps.filter { $0.start >= 2 - 1e-9 }
        XCTAssertFalse(last.isEmpty)
        XCTAssertTrue(last.allSatisfy { $0.from == 0 && $0.to == 0 }, "0 % stays silence")
        let empty = ProjectAudioMixPlan.make(segments: [], clipVolumes: [:], music: nil)
        XCTAssertTrue(empty.clipRamps.isEmpty, "no Clip audio: nothing added")
        XCTAssertTrue(empty.isUnity)
    }

    /// The live preview's fixed unit envelope × each Clip's tap gain equals the committed plan, ramp for ramp and at
    /// sampled times, with and without music headroom.
    func testLiveEndEnvelopeTimesTapGainEqualsThePlan() {
        for durations in [[3.0, 4.0], [4.7, 0.1, 0.1, 0.1], [0.2], [2, 0.2]] {
            let segments = backToBack(durations)
            let project = durations.reduce(0, +)
            for music in [nil, MusicTimeline(projectDuration: project, trackDuration: 30)] {
                let layout = PreviewAudioLayout(clipTrackID: 1, musicTrackIDs: music == nil ? [] : [2], segments: segments,
                                                clipsWithoutAudio: [], musicTrackID: music == nil ? nil : "x", musicTimeline: music,
                                                musicPeak: 0.9, isMusicUnavailable: false)
                let levels = PreviewAudioLevels(clipVolumes: Dictionary([(segments[0].clipID, 70), (segments.last!.clipID, 40)]) { _, last in last },
                                                musicVolume: 100)
                let plan = layout.plan(levels: levels)
                let envelope = PreviewLiveAudio.clipEnvelope(layout: layout)
                let taps = PreviewLiveAudio.tapGains(layout: layout, levels: levels).clips
                XCTAssertEqual(envelope.count, plan.clipRamps.count, "\(durations)")
                for (unit, ramp) in zip(envelope, plan.clipRamps) {
                    XCTAssertEqual(unit.start, ramp.start)
                    XCTAssertEqual(unit.end, ramp.end)
                    let index = segments.lastIndex { $0.start <= (ramp.start + ramp.end) / 2 }!
                    XCTAssertEqual(unit.from * taps[index], ramp.from, accuracy: 1e-6)
                    XCTAssertEqual(unit.to * taps[index], ramp.to, accuracy: 1e-6)
                }
                for step in 0...200 {
                    let t = project * Double(step) / 200
                    let index = segments.lastIndex { $0.start <= t }!
                    let unit = envelope.last { t >= $0.start && t <= $0.end }!
                    let span = unit.end - unit.start
                    let factor = unit.from + (unit.to - unit.from) * Float(span > 0 ? (t - unit.start) / span : 0)
                    XCTAssertEqual(factor * taps[index], plan.clipLevel(at: t), accuracy: 1e-5, "\(durations) t = \(t)")
                }
            }
        }
    }

    func testTheTrimTimelineHasNoEndEnvelope() {
        let layout = PreviewAudioLayout(clipTrackID: 1, musicTrackIDs: [], segments: backToBack([2]), clipsWithoutAudio: [],
                                        musicTrackID: nil, musicTimeline: nil, musicPeak: 0, isMusicUnavailable: false,
                                        fadesAtProjectEnd: false)
        XCTAssertTrue(PreviewLiveAudio.clipEnvelope(layout: layout).isEmpty)
        XCTAssertNil(layout.audioMix(levels: .unity), "100 % on the Trim screen: unprocessed")
        XCTAssertEqual(layout.plan(levels: .unity).clipLevel(at: 1.99), 1)
    }

}

// MARK: - Persistence

@MainActor
final class ProjectAudioPersistenceTests: XCTestCase {
    private func time(_ value: Int64) -> MediaTime { try! MediaTime(value: value, timescale: 600) }

    private func makeProject(_ count: Int = 3) throws -> VlogProject {
        let id = UUID()
        let clips = try (0..<count).map {
            try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\($0).mov"),
                         sourceDuration: time(1200), trimDuration: time(1200), sortOrder: $0)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func storeURL(_ label: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("\(label)-\(UUID().uuidString).store")
    }

    private func remove(_ url: URL) { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }

    func testDefaultsStoreNothingAndEditsRoundTrip() throws {
        let url = storeURL("audio-roundtrip")
        defer { remove(url) }
        var project = try makeProject()
        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        try repository.create(project)
        var rows = try ModelContext(container).fetch(FetchDescriptor<PersistedVlogClip>())
        XCTAssertTrue(rows.allSatisfy { $0.audioVolume == nil }, "100 % is stored as absent")
        var projectRow = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<PersistedVlogProject>()).first)
        XCTAssertNil(projectRow.musicTrackID)
        XCTAssertNil(projectRow.musicVolume)

        try project.setAudio(clipVolumes: [project.clips[0].id: 0, project.clips[2].id: 55],
                             music: try ProjectMusic(trackID: "first-train", volume: 40))
        try repository.update(project)
        rows = try ModelContext(container).fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(rows.map(\.audioVolume), [0, nil, 55])
        projectRow = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<PersistedVlogProject>()).first)
        XCTAssertEqual(projectRow.musicTrackID, "first-train")
        XCTAssertEqual(projectRow.musicVolume, 40)
        let reread = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: project.id))
        XCTAssertEqual(reread.clips.map(\.audioVolume), [0, 100, 55])
        XCTAssertEqual(reread.music?.volume, 40, "a saved music volume is kept as saved, never replaced by the initial value")
        XCTAssertEqual(reread.music, try ProjectMusic(trackID: "first-train", volume: 40))

        // Removing the music clears both attributes; restoring 100 % clears the Clip value.
        try project.setAudio(clipVolumes: [project.clips[0].id: 100], music: nil)
        try repository.update(project)
        projectRow = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<PersistedVlogProject>()).first)
        XCTAssertNil(projectRow.musicTrackID)
        XCTAssertNil(projectRow.musicVolume)
        rows = try ModelContext(container).fetch(FetchDescriptor<PersistedVlogClip>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(rows.map(\.audioVolume), [nil, nil, 55])
    }

    func testHalfWrittenMusicOrOutOfRangeVolumeIsInvalidMetadataNeverGuessed() throws {
        let url = storeURL("audio-invalid")
        defer { remove(url) }
        let project = try makeProject(1)
        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        try SwiftDataProjectRepository(modelContext: container.mainContext).create(project)
        let context = ModelContext(container)
        let projectRow = try XCTUnwrap(try context.fetch(FetchDescriptor<PersistedVlogProject>()).first)
        projectRow.musicTrackID = "first-train"
        try context.save()
        XCTAssertThrowsError(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: project.id))
        projectRow.musicVolume = 40
        let clipRow = try XCTUnwrap(try context.fetch(FetchDescriptor<PersistedVlogClip>()).first)
        clipRow.audioVolume = 101
        try context.save()
        XCTAssertThrowsError(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: project.id))
        clipRow.audioVolume = 7
        try context.save()
        let loaded = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: project.id))
        XCTAssertEqual(loaded.clips[0].audioVolume, 7)
        XCTAssertEqual(loaded.music?.trackID, "first-train")
    }

    /// A store written before ADR-057 (no audio attributes) opens through lightweight migration: every Clip at 100 %, no
    /// music, and reading it writes nothing; an audio edit afterwards round-trips.
    func testPreAudioStoreMigratesAndOpeningDoesNotRewriteIt() throws {
        let url = storeURL("legacy-audio")
        defer { remove(url) }
        let projectID = UUID(), clipID = UUID()
        try writePreAudioStore(at: url, projectID: projectID, clipID: clipID)

        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let repository = SwiftDataProjectRepository(modelContext: container.mainContext)
        var project = try XCTUnwrap(try repository.project(id: projectID))
        XCTAssertEqual(project.clips.first?.audioVolume, 100)
        XCTAssertNil(project.music)
        XCTAssertEqual(project.clips.first?.trimDuration, time(1900))
        XCTAssertFalse(container.mainContext.hasChanges, "opening never dirties the store")
        let row = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<PersistedVlogClip>()).first)
        XCTAssertNil(row.audioVolume)

        try project.setAudio(clipVolumes: [clipID: 30], music: try ProjectMusic(trackID: "home-again", volume: 40))
        try repository.update(project)
        let reread = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: ModelContext(container)).project(id: projectID))
        XCTAssertEqual(reread.clips.first?.audioVolume, 30)
        XCTAssertEqual(reread.music?.trackID, "home-again")
    }

    /// The current model minus the three ADR-057 attributes: the shape the previous app version wrote.
    private func writePreAudioStore(at url: URL, projectID: UUID, clipID: UUID) throws {
        let model = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: [PersistedVlogProject.self, PersistedVlogClip.self]))
        let legacy = try XCTUnwrap(model.copy() as? NSManagedObjectModel)
        let projectEntity = try XCTUnwrap(legacy.entitiesByName["PersistedVlogProject"])
        projectEntity.properties = projectEntity.properties.filter { !["musicTrackID", "musicVolume"].contains($0.name) }
        let clipEntity = try XCTUnwrap(legacy.entitiesByName["PersistedVlogClip"])
        clipEntity.properties = clipEntity.properties.filter { $0.name != "audioVolume" }
        XCTAssertNil(clipEntity.attributesByName["audioVolume"])
        XCTAssertNil(projectEntity.attributesByName["musicTrackID"])
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: legacy)
        _ = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(.mainQueue)
        context.persistentStoreCoordinator = coordinator
        let now = Date()
        let projectObject = NSManagedObject(entity: projectEntity, insertInto: context)
        projectObject.setValue(projectID, forKey: "id")
        projectObject.setValue(now, forKey: "createdAt")
        projectObject.setValue(now, forKey: "updatedAt")
        projectObject.setValue(ProjectOrientation.portrait9x16.rawValue, forKey: "orientationRawValue")
        let clipObject = NSManagedObject(entity: clipEntity, insertInto: context)
        let values: [String: Any] = [
            "id": clipID, "sourceKindRawValue": ClipSourceKind.imported.rawValue, "mediaRelativePath": "p/legacy.mov", "createdAt": now,
            "sourceDurationValue": Int64(1920), "sourceDurationTimescale": Int32(600), "trimStartValue": Int64(0),
            "trimStartTimescale": Int32(600), "trimDurationValue": Int64(1900), "trimDurationTimescale": Int32(600), "sortOrder": 0,
        ]
        for (key, value) in values { clipObject.setValue(value, forKey: key) }
        clipObject.setValue(projectObject, forKey: "project")
        try context.save()
        for store in coordinator.persistentStores { try coordinator.remove(store) }
    }
}

// MARK: - Sound draft (one transaction)

@MainActor
final class SoundEditModelTests: XCTestCase {
    private func time(_ value: Int64) -> MediaTime { try! MediaTime(value: value, timescale: 600) }

    private func makeProject(_ durations: [Int64] = [1200, 1800, 900]) throws -> VlogProject {
        let id = UUID()
        let clips = try durations.enumerated().map { index, value in
            try VlogClip(projectID: id, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("p/c\(index).mov"),
                         sourceDuration: time(value), trimDuration: time(value), sortOrder: index)
        }
        return try VlogProject(id: id, orientation: .portrait9x16, clips: clips)
    }

    private func makeEditor(_ project: VlogProject, repository: (any ProjectRepository)? = nil) throws -> (ProjectEditorModel, FailableProjectRepository) {
        let failable = FailableProjectRepository(inner: repository)
        try failable.create(project)
        return (ProjectEditorModel(project: project, repository: failable, thumbnails: FakeClipThumbnailProvider()), failable)
    }

    func testOpeningStartsFromTheCommittedValuesAndChangesNothing() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        XCTAssertTrue(model.canBeginSound)
        XCTAssertTrue(model.beginSound())
        let session = try XCTUnwrap(model.soundSession)
        XCTAssertNil(session.musicTrackID, "No Music by default")
        XCTAssertTrue(project.clips.allSatisfy { session.volume(of: $0.id) == 100 })
        XCTAssertFalse(session.repeatsCurrentClip, "whole-project playback is the default (ADR-059)")
        XCTAssertFalse(session.hasChanges)
        XCTAssertFalse(model.canUndo, "Undo waits for 적용")
        XCTAssertFalse(model.canBeginEditing, "one draft at a time")
        XCTAssertFalse(model.holdsPreviewPlayback, "the Sound screen plays the preview")
        model.setSoundRepeats(true)
        XCTAssertFalse(model.soundSession?.hasChanges ?? true, "repeat is a temporary playback preference, never saved")
        XCTAssertEqual(repository.updateCount, 0)
    }

    func testClipVolumesAreIndependentAndMuteRestoresTheLastVolume() throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginSound()
        let (a, b) = (project.clips[0].id, project.clips[1].id)
        model.setSoundClipVolume(62, for: a)
        XCTAssertEqual(model.soundSession?.volume(of: a), 62)
        XCTAssertEqual(model.soundSession?.volume(of: b), 100, "other Clips keep theirs")
        model.toggleSoundClipMute(a)
        XCTAssertEqual(model.soundSession?.volume(of: a), 0)
        model.toggleSoundClipMute(a)
        XCTAssertEqual(model.soundSession?.volume(of: a), 62, "unmute restores the last non-zero volume")
        model.setSoundClipVolume(0, for: b)
        model.toggleSoundClipMute(b)
        XCTAssertEqual(model.soundSession?.volume(of: b), 100, "a Clip that was never lowered comes back at 100 %")
        model.setSoundClipVolume(140, for: a)
        XCTAssertEqual(model.soundSession?.volume(of: a), 100, "clamped")
        model.setSoundClipVolume(50, for: UUID())
        XCTAssertEqual(model.soundSession?.clipVolumes.count, 3, "an unknown Clip is ignored")
    }

    /// A drag that began on Clip 1 stays on Clip 1 even when playback (and the selection) moves to Clip 2.
    func testAnAdjustmentStaysWithTheClipItBeganOn() throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginSound()
        let (a, b) = (project.clips[0].id, project.clips[1].id)
        let bound = try XCTUnwrap(model.selectedClipID)
        XCTAssertEqual(bound, a)
        model.setSoundClipVolume(80, for: bound)
        model.select(b)    // playback crossed the boundary
        model.setSoundClipVolume(45, for: bound)
        XCTAssertEqual(model.soundSession?.volume(of: a), 45)
        XCTAssertEqual(model.soundSession?.volume(of: b), 100, "never the Clip playback moved into")
    }

    func testMusicChoiceVolumeMuteAndNoMusic() throws {
        let (model, _) = try makeEditor(try makeProject())
        model.beginSound()
        model.setSoundMusicVolume(70)
        XCTAssertEqual(model.soundSession?.musicVolume, 50, "no music, nothing to adjust")
        model.toggleSoundMusicMute()
        XCTAssertNil(model.soundSession?.music)
        model.chooseSoundMusic("morning-light")
        XCTAssertEqual(model.soundSession?.music, try ProjectMusic(trackID: "morning-light", volume: 50), "starts at 50 %")
        model.setSoundMusicVolume(65)
        model.chooseSoundMusic("window-seat")
        XCTAssertEqual(model.soundSession?.music, try ProjectMusic(trackID: "window-seat", volume: 65), "switching keeps the volume")
        model.toggleSoundMusicMute()
        XCTAssertEqual(model.soundSession?.musicVolume, 0)
        model.toggleSoundMusicMute()
        XCTAssertEqual(model.soundSession?.musicVolume, 65)
        model.chooseSoundMusic("not-in-the-catalog")
        XCTAssertEqual(model.soundSession?.musicTrackID, "window-seat", "only catalog tracks")
        model.chooseSoundMusic(nil)
        XCTAssertNil(model.soundSession?.music)
        model.chooseSoundMusic("little-steps")
        XCTAssertEqual(model.soundSession?.musicVolume, 50, "music after No Music starts again at 50 %")
    }

    func testCancelDiscardsTheWholeSession() throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginSound()
        model.setSoundClipVolume(10, for: project.clips[0].id)
        model.select(project.clips[2].id)
        model.setSoundClipVolume(0, for: project.clips[2].id)
        model.chooseSoundMusic("sunday-walk")
        model.cancelSound()
        XCTAssertNil(model.soundSession)
        XCTAssertEqual(model.project, project)
        XCTAssertEqual(repository.updateCount, 0)
        XCTAssertFalse(model.canUndo)
    }

    func testChangingAndChangingBackAppliesWithoutASaveOrHistory() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginSound()
        model.setSoundClipVolume(30, for: project.clips[1].id)
        model.chooseSoundMusic("first-train")
        model.setSoundClipVolume(100, for: project.clips[1].id)
        model.chooseSoundMusic(nil)
        XCTAssertFalse(model.soundSession?.hasChanges ?? true)
        let done = await model.applySound()
        XCTAssertTrue(done)
        XCTAssertNil(model.soundSession)
        XCTAssertEqual(repository.updateCount, 0, "no save")
        XCTAssertFalse(model.canUndo, "no history entry")
    }

    func testApplyIsOneSaveAndOneUndoStepForEveryChange() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginSound()
        model.setSoundClipVolume(25, for: project.clips[0].id)
        model.select(project.clips[2].id)
        model.setSoundClipVolume(0, for: project.clips[2].id)
        model.chooseSoundMusic("slow-morning")
        model.setSoundMusicVolume(55)
        let done = await model.applySound()
        XCTAssertTrue(done)
        XCTAssertNil(model.soundSession)
        XCTAssertEqual(repository.updateCount, 1, "one save")
        let applied = model.project
        XCTAssertEqual(applied.clips.map(\.audioVolume), [25, 100, 0])
        XCTAssertEqual(applied.music, try ProjectMusic(trackID: "slow-morning", volume: 55))
        XCTAssertEqual(model.undoTarget, .sound)
        XCTAssertEqual(applied.clips.map(\.trimDuration), project.clips.map(\.trimDuration), "nothing else changes")

        _ = await model.undo()
        XCTAssertEqual(model.project.clips.map(\.audioVolume), [100, 100, 100], "one Undo restores every Clip …")
        XCTAssertNil(model.project.music, "… and the music together")
        XCTAssertEqual(repository.updateCount, 2)
        _ = await model.redo()
        XCTAssertEqual(model.project.clips.map(\.audioVolume), [25, 100, 0])
        XCTAssertEqual(model.project.music, applied.music)
        XCTAssertEqual(repository.updateCount, 3)
    }

    func testSaveFailureKeepsTheCommittedStateAndTheDraft() async throws {
        let project = try makeProject()
        let (model, repository) = try makeEditor(project)
        model.beginSound()
        model.setSoundClipVolume(15, for: project.clips[0].id)
        model.chooseSoundMusic("table-for-two")
        repository.updateFails = true
        let failed = await model.applySound()
        XCTAssertFalse(failed)
        XCTAssertEqual(model.project, project, "the committed settings are untouched")
        XCTAssertEqual(model.soundSession?.volume(of: project.clips[0].id), 15, "the draft is kept to retry")
        XCTAssertEqual(model.soundSession?.musicTrackID, "table-for-two")
        XCTAssertFalse(model.canUndo)
        repository.updateFails = false
        model.editorMessage = nil
        let done = await model.applySound()
        XCTAssertTrue(done)
        XCTAssertEqual(model.project.clips[0].audioVolume, 15)
        XCTAssertEqual(model.project.music?.trackID, "table-for-two")
    }

    /// The volume belongs to the Clip: it moves with a reorder, survives a Trim, and a deleted Clip's volume comes back
    /// with its Undo. Derived music timing follows the new Project duration without any stored value.
    func testVolumeFollowsItsClipThroughReorderTrimAndDeletion() async throws {
        let project = try makeProject()
        let (model, _) = try makeEditor(project)
        model.beginSound()
        model.setSoundClipVolume(33, for: project.clips[0].id)
        model.chooseSoundMusic("first-train")
        _ = await model.applySound()

        XCTAssertTrue(model.beginReorder(clipID: project.clips[0].id))
        model.previewReorder(toIndex: 2)
        _ = await model.commitReorder()?.value
        XCTAssertEqual(model.project.clips.last?.id, project.clips[0].id)
        XCTAssertEqual(model.project.clips.last?.audioVolume, 33, "the volume moved with its Clip")

        model.select(project.clips[0].id)
        model.beginEditing()
        model.moveTrimStart(toSeconds: 0.5)
        _ = await model.commitEditing()
        let trimmed = try XCTUnwrap(model.project.clips.first { $0.id == project.clips[0].id })
        XCTAssertLessThan(trimmed.trimDuration, project.clips[0].trimDuration)
        XCTAssertEqual(trimmed.audioVolume, 33, "Trim keeps it")
        XCTAssertEqual(model.project.music?.trackID, "first-train", "and the music")

        _ = await model.deleteClip(id: project.clips[0].id)
        XCTAssertFalse(model.project.clips.contains { $0.id == project.clips[0].id })
        _ = await model.undo()
        XCTAssertEqual(model.project.clips.first { $0.id == project.clips[0].id }?.audioVolume, 33, "Undo of the deletion restores it")
    }

    func testSettingsPersistAcrossRelaunch() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sound-relaunch-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        let project = try makeProject()
        do {
            let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
            let (model, _) = try makeEditor(project, repository: SwiftDataProjectRepository(modelContext: container.mainContext))
            model.beginSound()
            model.setSoundClipVolume(0, for: project.clips[1].id)
            model.chooseSoundMusic("where-the-sky-ends")
            model.setSoundMusicVolume(72)
            let done = await model.applySound()
            XCTAssertTrue(done)
        }
        let container = try MellowModelContainer.makePersistentContainer(storeURL: url)
        let loaded = try XCTUnwrap(try SwiftDataProjectRepository(modelContext: container.mainContext).project(id: project.id))
        XCTAssertEqual(loaded.clips.map(\.audioVolume), [100, 0, 100])
        XCTAssertEqual(loaded.music, try ProjectMusic(trackID: "where-the-sky-ends", volume: 72))
    }
}

// MARK: - Rendered mix (composition + audio mix)

/// Fixed bundled-music locations for tests (the catalog IDs point at synthetic files).
struct FixedMusicResolver: BundledMusicResolving {
    let urls: [String: URL]
    func url(for trackID: String) -> URL? { urls[trackID] }
}

final class ProjectAudioRenderTests: XCTestCase {
    private var scratch: URL!
    private let projectID = UUID()
    private static let rate = 48_000.0

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("audio-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("Media"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: scratch) }

    // MARK: Helpers

    private func clip(_ name: String, seconds: Int64, order: Int) throws -> VlogClip {
        let duration = try MediaTime(value: seconds * 600, timescale: 600)
        return try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                            sourceDuration: duration, trimDuration: duration, sortOrder: order)
    }

    private func media(_ name: String, seconds: Int, audio: Bool, amplitude: Double = 8000) async throws {
        try await PreviewMediaFixture.write(.init(width: 180, height: 320, frames: seconds * 30, audio: audio, toneAmplitude: amplitude),
                                            to: scratch.appendingPathComponent("Media/\(name).mov"))
    }

    /// A stereo 32-bit float 48 kHz 440 Hz tone: a stand-in for a bundled track.
    private func music(seconds: Double, amplitude: Float, name: String = "music") throws -> URL {
        let url = scratch.appendingPathComponent("\(name).caf")
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Self.rate, AVNumberOfChannelsKey: 2,
                                       AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frames = AVAudioFrameCount(seconds * Self.rate)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
        buffer.frameLength = frames
        for channel in 0..<2 {
            let samples = buffer.floatChannelData![channel]
            for i in 0..<Int(frames) { samples[i] = amplitude * Float(sin(2 * Double.pi * 440 * Double(i) / Self.rate)) }
        }
        try file.write(from: buffer)
        return url
    }

    private func builder(music: [String: URL] = [:]) -> VideoCompositionBuilder {
        var builder = VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch))
        builder.musicResolver = FixedMusicResolver(urls: music)
        builder.peaks = ClipAudioPeakCache()
        return builder
    }

    private func request(_ clips: [VlogClip], music: String? = nil) -> PreviewCompositionRequest {
        var request = PreviewCompositionRequest(projectID: projectID, orientation: .portrait9x16, clips: clips.map(PreviewSourceClip.init))
        request.musicTrackID = music
        return request
    }

    /// The mixed output as an offline reader hears it (interleaved stereo float at 48 kHz), optionally from `start`.
    private func render(_ built: BuiltPreviewComposition, mix: AVAudioMix?, from start: Double = 0) async throws -> [Float] {
        let tracks = try await built.asset.loadTracks(withMediaType: .audio)
        let reader = try AVAssetReader(asset: built.asset)
        if start > 0 {
            reader.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 48_000), end: built.timeline.duration)
        }
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Self.rate, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ])
        output.audioMix = mix
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var all: [Float] = []
        while let buffer = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let count = CMBlockBufferGetDataLength(block) / MemoryLayout<Float>.size
            var samples = [Float](repeating: 0, count: count)
            _ = samples.withUnsafeMutableBytes {
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count * MemoryLayout<Float>.size, destination: $0.baseAddress!)
            }
            all.append(contentsOf: samples)
        }
        XCTAssertEqual(reader.status, .completed)
        return all
    }

    /// RMS of the left channel over a 50 ms window (22 whole cycles of 440 Hz) centred on `t` (seconds from `origin`).
    private func rms(_ samples: [Float], at t: Double, origin: Double = 0) -> Double {
        let half = Int(0.025 * Self.rate)
        let centre = Int((t - origin) * Self.rate)
        let range = max(0, centre - half)..<min(samples.count / 2, centre + half)
        guard !range.isEmpty else { return 0 }
        let sum = range.reduce(0.0) { $0 + Double(samples[$1 * 2]) * Double(samples[$1 * 2]) }
        return (sum / Double(range.count)).squareRoot()
    }

    private func peak(_ samples: [Float]) -> Float { samples.reduce(0) { max($0, abs($1)) } }

    // MARK: Tests

    func testClipVolumesApplyExactGainsAndZeroIsSilenceWhileFullVolumeIsUntouched() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let built = try await builder().build(request(clips))
        // ADR-057 Revision 3: even with no music and every Clip at 100 % the Project's end fade needs a mix.
        XCTAssertNotNil(built.audioMix(levels: .unity))
        XCTAssertNotNil(built.audioMix(levels: PreviewAudioLevels(clips: clips, music: nil)))
        let levels = PreviewAudioLevels(clipVolumes: [clips[0].id: 100, clips[1].id: 40, clips[2].id: 0])
        let mix = try XCTUnwrap(built.audioMix(levels: levels))
        let reference = try await render(built, mix: nil)
        let mixed = try await render(built, mix: mix)
        let unity = rms(mixed, at: 1) / rms(reference, at: 1)
        XCTAssertEqual(unity, 1, accuracy: 0.01, "100 % is the original level")
        XCTAssertEqual(rms(mixed, at: 3) / rms(reference, at: 3), 0.16, accuracy: 0.005, "40 % is 0.16 (−15.9 dB)")
        XCTAssertLessThan(rms(mixed, at: 5), 1e-5, "0 % is silence")
        XCTAssertGreaterThan(rms(reference, at: 5), 0.05)
        XCTAssertEqual(built.audio.clipsWithoutAudio, [])
    }

    /// 6 s Project over a 4 s track: two repetitions on two layers crossfading 2–4 s; 1 s fade-in, 2 s fade-out. The
    /// tone repeats in phase (880 whole cycles in 2 s), so the crossfade's level is exactly the bed level.
    func testMusicFadesLoopsWithACrossfadeAndSeeksToTheSameLevel() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: false) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let track = "a-little-moment"
        let amplitude: Float = 0.5
        let built = try await builder(music: [track: try music(seconds: 4, amplitude: amplitude)]).build(request(clips, music: track))
        XCTAssertFalse(built.audio.isMusicUnavailable)
        XCTAssertEqual(built.audio.musicTrackIDs.count, 2, "two alternating music layers")
        let timeline = try XCTUnwrap(built.audio.musicTimeline)
        XCTAssertEqual(timeline.placements.map(\.start), [0, 2])
        XCTAssertEqual(built.audio.clipsWithoutAudio, Set(clips.map(\.id)))
        let assetDuration = try await built.asset.load(.duration)
        XCTAssertEqual(CMTimeCompare(assetDuration, CMTime(value: 6, timescale: 1)), 0, "music never extends the Project")

        let full = PreviewAudioLevels(clipVolumes: [:], musicVolume: 100)
        let plan = built.audio.plan(levels: full)
        XCTAssertEqual(plan.headroom, 1, "music alone below full scale is never attenuated")
        let rendered = try await render(built, mix: built.audioMix(levels: full))
        let steady = Double(amplitude) / 2.squareRoot()
        for t in [0.25, 0.5, 0.75, 1.5, 2.5, 3.0, 3.5, 4.5, 5.0, 5.5] {
            let expected = steady * Double(plan.musicLevel(at: t))
            XCTAssertEqual(rms(rendered, at: t), expected, accuracy: 0.02 * steady + 0.003, "t = \(t)")
        }
        XCTAssertEqual(rms(rendered, at: 3.0), steady, accuracy: 0.02 * steady, "mid-crossfade: no dip, no bump")
        XCTAssertLessThan(peak(rendered), amplitude * 1.01)

        // 40 % (the earlier default) and 50 % (the initial value since 2026-12-21).
        let quiet = try await render(built, mix: built.audioMix(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: 40)))
        XCTAssertEqual(rms(quiet, at: 3) / rms(rendered, at: 3), 0.16, accuracy: 0.005)
        let initial = try await render(built, mix: built.audioMix(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: AudioVolume.musicInitial)))
        XCTAssertEqual(rms(initial, at: 3) / rms(rendered, at: 3), 0.25, accuracy: 0.006, "50 % is 0.25 (−12.0 dB)")

        // Seeking into the fade-in, the crossfade and the fade-out hears the level of playing through.
        for start in [0.4, 2.5, 4.6] {
            let seeked = try await render(built, mix: built.audioMix(levels: full), from: start)
            for t in [start + 0.1, start + 0.3, min(start + 0.9, 5.9)] {
                XCTAssertEqual(rms(seeked, at: t, origin: start), rms(rendered, at: t), accuracy: 0.02 * steady + 0.003, "seek \(start) → \(t)")
            }
        }
    }

    func testLoudClipsUnderFullMusicNeverClip() async throws {
        let track = try XCTUnwrap(BundledMusicCatalog.track(id: "slow-morning"))
        for name in ["a", "b"] { try await media(name, seconds: 3, audio: true, amplitude: 31_000) }
        let clips = [try clip("a", seconds: 3, order: 0), try clip("b", seconds: 3, order: 1)]
        let built = try await builder(music: [track.id: try music(seconds: 8, amplitude: track.peakAmplitude * 0.97)])
            .build(request(clips, music: track.id))
        let full = PreviewAudioLevels(clipVolumes: [:], musicVolume: 100)
        let plan = built.audio.plan(levels: full)
        let clipPeak = try XCTUnwrap(built.audio.segments.map(\.peak).max())
        XCTAssertGreaterThan(clipPeak + track.peakAmplitude, 1.3, "unattenuated the sum would clip")
        XCTAssertLessThan(plan.headroom, 0.8)
        let rendered = try await render(built, mix: built.audioMix(levels: full))
        XCTAssertLessThanOrEqual(peak(rendered), 1.0, "never past full scale")
        XCTAssertGreaterThan(peak(rendered), 0.6, "and not crushed")
        // The earlier 40 % default over these near-full-scale Clips needs less than 1 dB (0.898 measured on the Simulator).
        let earlierPlan = built.audio.plan(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: 40))
        XCTAssertGreaterThan(earlierPlan.headroom, 0.85)
        // The 50 % initial value needs about 1.4 dB (0.848 measured on the Simulator) — still mild, and above full music.
        let defaultPlan = built.audio.plan(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: AudioVolume.musicInitial))
        XCTAssertGreaterThan(defaultPlan.headroom, 0.80)
        XCTAssertLessThan(defaultPlan.headroom, earlierPlan.headroom)
        XCTAssertGreaterThan(defaultPlan.headroom, plan.headroom)
        let defaultRender = try await render(built, mix: built.audioMix(levels: PreviewAudioLevels(clipVolumes: [:], musicVolume: AudioVolume.musicInitial)))
        XCTAssertLessThanOrEqual(peak(defaultRender), 1.0)
    }

    func testAProjectShorterThanTheTrackPlaysItOnceCutAtTheEnd() async throws {
        try await media("a", seconds: 2, audio: true)
        let clips = [try clip("a", seconds: 2, order: 0)]
        let id = "home-again"
        let built = try await builder(music: [id: try music(seconds: 5, amplitude: 0.4)]).build(request(clips, music: id))
        XCTAssertEqual(built.audio.musicTimeline?.placements, [.init(layer: 0, start: 0, duration: 2)])
        XCTAssertEqual(built.audio.musicTrackIDs.count, 1)
        let timeline = try XCTUnwrap(built.audio.musicTimeline)
        XCTAssertEqual(timeline.fadeInDuration, 2.0 / 6, accuracy: 1e-9, "short Project: duration / 6 in")
        XCTAssertEqual(timeline.fadeOutDuration, 2.0 / 3, accuracy: 1e-9, "and duration / 3 out")
        let tracks = try await built.asset.loadTracks(withMediaType: .audio)
        for track in tracks {
            let range = try await track.load(.timeRange)
            XCTAssertLessThanOrEqual(CMTimeCompare(range.end, CMTime(value: 2, timescale: 1)), 0)
        }
    }

    func testMissingOrUnreadableMusicPlaysTheClipsWithoutIt() async throws {
        try await media("a", seconds: 1, audio: true)
        let clips = [try clip("a", seconds: 1, order: 0)]
        let missing = try await builder().build(request(clips, music: "first-train"))
        XCTAssertTrue(missing.audio.isMusicUnavailable)
        XCTAssertTrue(missing.audio.musicTrackIDs.isEmpty)
        let garbage = scratch.appendingPathComponent("broken.m4a")
        try Data("not audio".utf8).write(to: garbage)
        let unreadable = try await builder(music: ["first-train": garbage]).build(request(clips, music: "first-train"))
        XCTAssertTrue(unreadable.audio.isMusicUnavailable)
        let tracks = try await unreadable.asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1, "only the Clips' sound")
        let unknown = try await builder(music: ["first-train": garbage]).build(request(clips, music: "unknown-track"))
        XCTAssertTrue(unknown.audio.isMusicUnavailable, "an ID the catalog does not know")
    }

    func testPeakMeasurementReadsTheFileAndTreatsSilenceAndFailureSafely() async throws {
        try await media("loud", seconds: 1, audio: true, amplitude: 16_384)
        try await media("silent", seconds: 1, audio: false)
        let loud = await ClipAudioPeakCache.measure(scratch.appendingPathComponent("Media/loud.mov"))
        XCTAssertEqual(loud, 0.5, accuracy: 0.06)
        let silent = await ClipAudioPeakCache.measure(scratch.appendingPathComponent("Media/silent.mov"))
        XCTAssertEqual(silent, 0, "no audio track")
        let broken = scratch.appendingPathComponent("Media/broken.mov")
        try Data(repeating: 7, count: 2048).write(to: broken)
        let unreadable = await ClipAudioPeakCache.measure(broken)
        XCTAssertTrue(unreadable == 0 || unreadable == 1, "never a guess in between")
    }
}

// MARK: - Live preview mix and repeat

@MainActor
final class EditorPreviewAudioTests: XCTestCase {
    private let projectID = UUID()
    private var engine: ScriptedPreviewEngine!
    private var builder: ControlledPreviewBuilder!
    private var controller: EditorPreviewController!

    override func setUp() async throws {
        engine = ScriptedPreviewEngine()
        builder = ControlledPreviewBuilder()
        controller = EditorPreviewController(builder: builder, usage: PreviewMediaUsageRegistry(), engine: engine)
    }

    private func clip(_ order: Int, duration600: Int64) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .recorded, mediaRelativePath: try RelativeMediaPath("Media/\(order).mov"),
                     sourceDuration: try MediaTime(value: duration600, timescale: 600), trimDuration: try MediaTime(value: duration600, timescale: 600),
                     sortOrder: order)
    }

    private func t(_ value: Int64) -> CMTime { CMTime(value: value, timescale: 600) }

    private func settle(until condition: @MainActor () async -> Bool = { true }) async {
        for _ in 0..<200 {
            await Task.yield()
            if await condition() { return }
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    private func ready(_ clips: [VlogClip], music: String? = nil) async {
        let availability = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, ClipAvailability.available) })
        controller.update(plan: PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: clips, availability: availability,
                                                 selectedClipID: clips.first?.id, musicTrackID: music),
                          selectedClipID: clips.first?.id)
        await settle { self.controller.phase == .ready }
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
    }

    func testTheMusicChoiceIsPartOfTheCompositionRequest() async throws {
        let clips = [try clip(0, duration600: 600)]
        await ready(clips, music: "first-train")
        let requests = await builder.requests
        XCTAssertEqual(requests.last?.musicTrackID, "first-train")
        let selected = PreviewPlan.make(projectID: projectID, orientation: .portrait9x16, clips: clips,
                                        availability: [clips[0].id: .unavailable(.mediaMissing)], selectedClipID: clips[0].id,
                                        musicTrackID: "first-train")
        XCTAssertNotEqual(selected.request?.musicTrackID, "first-train", "a single-Clip preview plays without the Project music")
    }

    /// With taps (the composition has audio): ONE mix per loaded composition; slider movement only retargets its
    /// taps — no new mix, no rebuild, no seek, no pause.
    func testLiveLevelsRetargetTheTapsWithoutReplacingTheMix() async throws {
        await builder.setWithAudio(true)
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await ready(clips)
        let live = try XCTUnwrap(controller.liveAudio, "taps installed with the composition")
        XCTAssertEqual(engine.audioMixes.count, 1, "the one mix of this composition")
        XCTAssertTrue(engine.audioMixes.last.flatMap { $0 } === live.mix)
        controller.play()
        let (seeks, pauses) = (engine.seeks.count, engine.pauseCount)
        for volume in stride(from: 100, through: 0, by: -5) {
            controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[0].id: volume]))
        }
        controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[0].id: 70, clips[1].id: 0]))
        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(engine.audioMixes.count, 1, "never replaced while a slider moves")
        let requests = await builder.requests
        XCTAssertEqual(requests.count, 1, "never a rebuild")
        XCTAssertEqual(engine.seeks.count, seeks, "never a seek")
        XCTAssertEqual(engine.pauseCount, pauses, "never a pause")
        XCTAssertTrue(controller.isPlaying)
        // The taps hold the new absolute gains (70 % = 0.49, 0 % = silence).
        let clipGain = try XCTUnwrap(live.clipGain)
        var first = [Float](repeating: 1, count: 2048), second = [Float](repeating: 1, count: 2048)
        clipGain.processForTesting(&first, channels: 1, start: 0.5, discontinuity: true)
        clipGain.processForTesting(&second, channels: 1, start: 1.5, discontinuity: true)
        XCTAssertEqual(first[100], 0.49, accuracy: 1e-6)
        XCTAssertEqual(second[100], 0, accuracy: 1e-6)
    }

    /// Fallback without taps (no audio track): slider movement changes only the mix, coalesced to the last value.
    func testLiveLevelsReplaceOnlyTheMixAndAreCoalesced() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 600)]
        await ready(clips)
        controller.play()
        let mixesBefore = engine.audioMixes.count
        let (seeks, pauses) = (engine.seeks.count, engine.pauseCount)
        for volume in stride(from: 100, through: 0, by: -5) {
            controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[0].id: volume]))
        }
        XCTAssertLessThanOrEqual(engine.audioMixes.count - mixesBefore, 1, "a burst applies at once only the first change")
        await settle { self.engine.audioMixes.count - mixesBefore >= 2 }
        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertLessThanOrEqual(engine.audioMixes.count - mixesBefore, 2, "then one trailing mix")
        XCTAssertEqual(controller.audioLevels.clipVolumes[clips[0].id], 0, "the last value wins")
        let requests = await builder.requests
        XCTAssertEqual(requests.count, 1, "never a rebuild")
        XCTAssertEqual(engine.seeks.count, seeks, "never a seek")
        XCTAssertEqual(engine.pauseCount, pauses, "never a pause")
        XCTAssertTrue(controller.isPlaying)
        controller.setAudioLevels(PreviewAudioLevels(clipVolumes: [clips[0].id: 0]))
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertLessThanOrEqual(engine.audioMixes.count - mixesBefore, 2, "an unchanged value applies nothing")
    }

    func testRepeatLoopsTheSelectedClipAndOffContinues() async throws {
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 900), try clip(2, duration600: 600)]
        await ready(clips)
        controller.setLoopClip(clips[1].id)
        XCTAssertEqual(engine.playbackEnds.last, t(1500), "the Clip's end")
        XCTAssertEqual(engine.seeks.last, t(600), "moved to the Clip's start")
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        controller.play()
        XCTAssertTrue(controller.isPlaying)
        let seeks = engine.seeks.count
        controller.engineDidPlayToEnd()
        XCTAssertEqual(engine.seeks.count, seeks + 1)
        XCTAssertEqual(engine.seeks.last, t(600), "back to the start of the same Clip")
        XCTAssertTrue(controller.isPlaying, "still playing")
        XCTAssertEqual(controller.activeClipID, clips[1].id)
        controller.setLoopClip(nil)
        XCTAssertEqual(engine.playbackEnds.last, .some(nil), "repeat off: plays on through the Project")
    }

    /// ADR-057 Revision 3: repeating the final Clip keeps its timing and the one installed mix; the fixed end fade is
    /// part of that Clip's span, so every repetition hears it, exactly as playing through does.
    func testRepeatingTheFinalClipKeepsItsTimingAndTheOneMixWithTheEndFade() async throws {
        await builder.setWithAudio(true)
        let clips = [try clip(0, duration600: 600), try clip(1, duration600: 900)]
        await ready(clips)
        let live = try XCTUnwrap(controller.liveAudio)
        controller.setLoopClip(clips[1].id)
        XCTAssertEqual(engine.playbackEnds.last, t(1500), "the final Clip's own end, which is the Project end")
        XCTAssertEqual(engine.seeks.last, t(600))
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        controller.play()
        controller.engineDidPlayToEnd()
        XCTAssertEqual(engine.seeks.last, t(600), "back to the start of the final Clip, unchanged")
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(engine.audioMixes.count, 1, "the loop never replaces the mix")
        XCTAssertTrue(engine.audioMixes.last.flatMap { $0 } === live.mix)
        let requests = await builder.requests
        let layout = ControlledPreviewBuilder.make(try XCTUnwrap(requests.last), withAudio: true).audio
        let fade = PreviewLiveAudio.clipEnvelope(layout: layout).filter { $0.from != $0.to }
        XCTAssertEqual(fade.first?.start ?? 0, 2.2, accuracy: 1e-9, "the last 0.3 s of the repeated Clip")
        XCTAssertEqual(fade.last?.end ?? 0, 2.5, accuracy: 1e-9)
    }
}

// MARK: - Live taps rendered by AVFoundation

extension ProjectAudioRenderTests {
    /// The persistent-tap mix, rendered offline, matches the committed mix of the same levels — including a level
    /// raised from a committed 0 and the music fades / crossfade — and a level change reaches the output through the
    /// same mix object.
    @MainActor func testLiveTapsRenderTheCommittedMixLevels() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let track = "a-little-moment"
        // 660 Hz music under the 440 Hz Clip tone: the 50 ms RMS window holds whole cycles of both, so the sum's RMS
        // does not depend on their relative phase.
        let built = try await builder(music: [track: try liveTone(seconds: 4, amplitude: 0.3, frequency: 660)]).build(request(clips, music: track))
        XCTAssertEqual(built.audio.musicTrackIDs.count, 2)

        let committed = PreviewAudioLevels(clipVolumes: [clips[0].id: 0, clips[1].id: 40, clips[2].id: 100], musicVolume: 40)
        let live = try XCTUnwrap(PreviewLiveAudio(layout: built.audio, levels: committed))
        let reference = try await render(built, mix: built.audioMix(levels: committed))
        let tapped = try await render(built, mix: live.mix)
        for t in [0.5, 1.5, 2.5, 3.0, 3.5, 4.5, 5.5] {
            XCTAssertEqual(rms(tapped, at: t), rms(reference, at: t), accuracy: 0.01 * rms(reference, at: t) + 2e-4, "t = \(t)")
        }
        XCTAssertLessThanOrEqual(peak(tapped), 1.0)

        let raised = PreviewAudioLevels(clipVolumes: [clips[0].id: 100, clips[1].id: 40, clips[2].id: 0], musicVolume: 100)
        live.apply(raised)
        let expected = try await render(built, mix: built.audioMix(levels: raised))
        let rendered = try await render(built, mix: live.mix)
        XCTAssertGreaterThan(rms(rendered, at: 0.5), 0.05, "a committed 0 can be raised")
        for t in [0.5, 1.5, 2.5, 3.0, 4.5, 5.5] {
            XCTAssertEqual(rms(rendered, at: t), rms(expected, at: t), accuracy: 0.01 * rms(expected, at: t) + 2e-4, "raised t = \(t)")
        }
        // Seeking into a Clip and into the crossfade lands on the same levels.
        for start in [2.5, 3.2] {
            let seeked = try await render(built, mix: live.mix, from: start)
            for t in [start + 0.1, start + 0.4] {
                XCTAssertEqual(rms(seeked, at: t, origin: start), rms(expected, at: t), accuracy: 0.01 * rms(expected, at: t) + 2e-4, "seek \(start) → \(t)")
            }
        }
    }

    /// ADR-057 Revision 3: the live mix (fixed unit end envelope × per-Clip taps) renders the committed end fade,
    /// with Clip level steps before it, after a level change, and after a seek into the window. Without music: a
    /// fading tone over another tone has a phase-dependent RMS, so the end fade is compared on the Clip sound alone.
    /// Measured (Simulator, 2026-12-21): with Clip level steps on the track, the committed mix's fade renders about
    /// 2 ms earlier than the live one (0.0013 RMS at 5.95 s on a 0.17 tone, 1/150 of the 0.3 s fade); with no steps
    /// they are identical. The window tolerance therefore allows 3 ms of timing (0.0018 at this fade slope).
    @MainActor func testLiveTapsRenderTheCommittedEndFade() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let built = try await builder().build(request(clips))
        let committed = PreviewAudioLevels(clipVolumes: [clips[0].id: 0, clips[1].id: 40, clips[2].id: 100])
        let live = try XCTUnwrap(PreviewLiveAudio(layout: built.audio, levels: committed))
        let times = [1.0, 3.0, 5.0, 5.6, 5.75, 5.8, 5.85, 5.9, 5.95]
        let reference = try await render(built, mix: built.audioMix(levels: committed))
        let tapped = try await render(built, mix: live.mix)
        let timing = { (t: Double) in t > 5.7 ? 0.0018 : 2e-4 }
        for t in times {
            XCTAssertEqual(rms(tapped, at: t), rms(reference, at: t), accuracy: 0.02 * rms(reference, at: t) + timing(t), "t = \(t)")
        }
        let quieter = PreviewAudioLevels(clipVolumes: [clips[0].id: 100, clips[1].id: 40, clips[2].id: 40])
        live.apply(quieter)
        let expected = try await render(built, mix: built.audioMix(levels: quieter))
        let rendered = try await render(built, mix: live.mix)
        for t in times {
            XCTAssertEqual(rms(rendered, at: t), rms(expected, at: t), accuracy: 0.02 * rms(expected, at: t) + timing(t), "40 % t = \(t)")
        }
        let seeked = try await render(built, mix: live.mix, from: 5.75)
        for t in [5.8, 5.85, 5.9] {
            XCTAssertEqual(rms(seeked, at: t, origin: 5.75), rms(expected, at: t), accuracy: 0.02 * rms(expected, at: t) + timing(t), "seek → \(t)")
        }
    }

    /// The taps shift nothing in time (audio / video synchronization).
    @MainActor func testLiveTapsAddNoTimeOffset() async throws {
        for name in ["a", "b"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1)]
        let built = try await builder().build(request(clips))
        let live = try XCTUnwrap(PreviewLiveAudio(layout: built.audio, levels: PreviewAudioLevels(clipVolumes: [clips[0].id: 50, clips[1].id: 50])))
        let reference = try await render(built, mix: built.audioMix(levels: PreviewAudioLevels(clipVolumes: [clips[0].id: 50, clips[1].id: 50])))
        let tapped = try await render(built, mix: live.mix)
        let centre = 48_000, window = 4_800
        var best = (lag: 0, error: Double.infinity)
        for lag in -200...200 {
            var error = 0.0
            for i in (centre - window)..<(centre + window) {
                let d = Double(tapped[(i + lag) * 2]) - Double(reference[i * 2])
                error += d * d
            }
            if error < best.error { best = (lag, error) }
        }
        XCTAssertEqual(best.lag, 0, "no offset")
        XCTAssertLessThan(best.error, 1e-6, "and the same samples")
    }

    private func liveTone(seconds: Double, amplitude: Float, frequency: Double) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tone-\(UUID().uuidString).caf")
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000.0, AVNumberOfChannelsKey: 2,
                                       AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frames = AVAudioFrameCount(seconds * 48_000)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
        buffer.frameLength = frames
        for channel in 0..<2 {
            let samples = buffer.floatChannelData![channel]
            for i in 0..<Int(frames) { samples[i] = amplitude * Float(sin(2 * Double.pi * frequency * Double(i) / 48_000)) }
        }
        try file.write(from: buffer)
        return url
    }
}

// MARK: - Project end fade of the original sound, rendered (ADR-057 Revision 3)

extension ProjectAudioRenderTests {
    private func trimmedClip(_ name: String, sourceSeconds: Int64, trim600: Int64, order: Int) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                     sourceDuration: try MediaTime(value: sourceSeconds * 600, timescale: 600),
                     trimDuration: try MediaTime(value: trim600, timescale: 600), sortOrder: order)
    }

    /// Over the left channel in `t ± half`: the measured level ratio mixed / reference, and the one `gain` predicts
    /// (weighted by the reference's own energy, so a short window on a changing gain is judged exactly).
    private func ratio(_ mixed: [Float], _ reference: [Float], at t: Double, half: Double = 0.01, origin: Double = 0,
                       gain: (Double) -> Double) -> (measured: Double, expected: Double) {
        let rate = 48_000.0
        let lower = max(0, Int((t - half) * rate)), upper = min(reference.count / 2, Int((t + half) * rate))
        var reference2 = 0.0, mixed2 = 0.0, expected2 = 0.0
        for frame in lower..<upper {
            let r = Double(reference[frame * 2])
            let m = Double(mixed[(frame - Int(origin * rate)) * 2])
            let g = gain(Double(frame) / rate)
            reference2 += r * r; mixed2 += m * m; expected2 += g * g * r * r
        }
        guard reference2 > 0 else { return (0, 0) }
        return ((mixed2 / reference2).squareRoot(), (expected2 / reference2).squareRoot())
    }

    private func assertFollowsPlan(_ mixed: [Float], _ reference: [Float], plan: ProjectAudioMixPlan, at times: [Double],
                                   origin: Double = 0, _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        for t in times {
            let (measured, expected) = ratio(mixed, reference, at: t, origin: origin) { Double(plan.clipLevel(at: $0)) }
            XCTAssertEqual(measured, expected, accuracy: 0.02 * expected + 0.002, "\(label) t = \(t)", file: file, line: line)
        }
    }

    func testOriginalSoundFadesOnlyAtTheProjectEnd() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let built = try await builder().build(request(clips))
        let plan = built.audio.plan(levels: .unity)
        XCTAssertEqual(plan.endFade?.start ?? 0, 5.7, accuracy: 1e-9)
        let reference = try await render(built, mix: nil)
        let mixed = try await render(built, mix: built.audioMix(levels: .unity))
        XCTAssertEqual(mixed.count, reference.count, "nothing added or cut")
        // Unchanged up to the window and at every Clip boundary: no fade-in, no dip at a cut.
        for t in [0.3, 1.0, 1.98, 2.0, 2.02, 3.0, 3.98, 4.0, 4.02, 5.0, 5.6, 5.68] {
            XCTAssertEqual(ratio(mixed, reference, at: t) { _ in 1 }.measured, 1, accuracy: 0.02, "t = \(t)")
        }
        // A linear fall inside the window, to about silence at the end.
        assertFollowsPlan(mixed, reference, plan: plan, at: [5.72, 5.75, 5.8, 5.85, 5.9, 5.95, 5.98], "play-through")
        let steady = rms(reference, at: 5)
        let tail = Array(mixed.suffix(96 * 2))
        XCTAssertLessThan(tail.reduce(0) { max($0, abs($1)) }, Float(0.01 * steady * 2.squareRoot()), "the last 2 ms are about silence")
        // Seeking into the window hears what playing through hears.
        let seeked = try await render(built, mix: built.audioMix(levels: .unity), from: 5.75)
        assertFollowsPlan(seeked, reference, plan: plan, at: [5.78, 5.8, 5.85, 5.9, 5.95], origin: 5.75, "seek 5.75")
    }

    func testAQuietFinalClipFadesFromItsOwnLevel() async throws {
        for name in ["a", "b", "c"] { try await media(name, seconds: 2, audio: true) }
        let clips = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1), try clip("c", seconds: 2, order: 2)]
        let built = try await builder().build(request(clips))
        let levels = PreviewAudioLevels(clipVolumes: [clips[2].id: 40])
        let plan = built.audio.plan(levels: levels)
        XCTAssertEqual(plan.clipLevel(at: 5.7), 0.16, accuracy: 1e-6, "the fade starts from 40 % = 0.16")
        let reference = try await render(built, mix: nil)
        let mixed = try await render(built, mix: built.audioMix(levels: levels))
        XCTAssertEqual(ratio(mixed, reference, at: 3) { _ in 1 }.measured, 1, accuracy: 0.02)
        XCTAssertEqual(ratio(mixed, reference, at: 5) { _ in 1 }.measured, 0.16, accuracy: 0.005)
        XCTAssertEqual(ratio(mixed, reference, at: 5.68) { _ in 1 }.measured, 0.16, accuracy: 0.005)
        assertFollowsPlan(mixed, reference, plan: plan, at: [5.72, 5.8, 5.85, 5.9, 5.95], "40 %")
    }

    func testASilentOrMutedFinalClipStaysSilentAndPlays() async throws {
        try await media("a", seconds: 2, audio: true)
        try await media("b", seconds: 2, audio: false)
        let silentLast = [try clip("a", seconds: 2, order: 0), try clip("b", seconds: 2, order: 1)]
        let built = try await builder().build(request(silentLast))
        XCTAssertEqual(built.audio.clipsWithoutAudio, [silentLast[1].id])
        let reference = try await render(built, mix: nil)
        let mixed = try await render(built, mix: built.audioMix(levels: .unity))
        XCTAssertEqual(ratio(mixed, reference, at: 1) { _ in 1 }.measured, 1, accuracy: 0.02, "the audible Clip is untouched")
        // The Clip track ends with the last audible Clip; whatever the reader returns after it is silence.
        let firstAfter: Int = (2 * 48_000 + 4_800) * 2
        let afterAudio: [Float] = mixed.count > firstAfter ? Array(mixed[firstAfter...]) : []
        XCTAssertLessThan(peak(afterAudio), 1e-5, "the silent final Clip stays silent through its fade")

        try await media("c", seconds: 2, audio: true)
        let mutedLast = [try clip("a", seconds: 2, order: 0), try clip("c", seconds: 2, order: 1)]
        let muted = try await builder().build(request(mutedLast))
        let mutedMix = try await render(muted, mix: muted.audioMix(levels: PreviewAudioLevels(clipVolumes: [mutedLast[1].id: 0])))
        XCTAssertLessThan(rms(mutedMix, at: 3.85), 1e-5, "0 % stays silence")
        XCTAssertGreaterThan(rms(mutedMix, at: 1), 0.05)
    }

    /// A 0.2 s final Clip: the 0.3 s window reaches 0.1 s into the previous Clip, continuous across the cut.
    func testAShortFinalClipFadesAcrossTheCut() async throws {
        try await media("a", seconds: 2, audio: true)
        try await media("b", seconds: 1, audio: true)
        let clips = [try clip("a", seconds: 2, order: 0), try trimmedClip("b", sourceSeconds: 1, trim600: 120, order: 1)]
        let built = try await builder().build(request(clips))
        let plan = built.audio.plan(levels: .unity)
        XCTAssertEqual(plan.endFade?.start ?? 0, 1.9, accuracy: 1e-9)
        let reference = try await render(built, mix: nil)
        let mixed = try await render(built, mix: built.audioMix(levels: .unity))
        for t in [1.0, 1.5, 1.88] {
            XCTAssertEqual(ratio(mixed, reference, at: t) { _ in 1 }.measured, 1, accuracy: 0.02, "t = \(t)")
        }
        assertFollowsPlan(mixed, reference, plan: plan, at: [1.92, 1.96, 1.985, 2.015, 2.05, 2.1, 2.15, 2.18], "0.2 s")
        let left = ratio(mixed, reference, at: 1.995, half: 0.004) { _ in 1 }.measured
        let right = ratio(mixed, reference, at: 2.005, half: 0.004) { _ in 1 }.measured
        XCTAssertEqual(left, right, accuracy: 0.06, "no step at the cut (the factor moves 0.033 in 10 ms)")
        let seeked = try await render(built, mix: built.audioMix(levels: .unity), from: 1.95)
        assertFollowsPlan(seeked, reference, plan: plan, at: [1.97, 2.0, 2.05, 2.1, 2.15], origin: 1.95, "seek 1.95")
    }
}
