import AVFoundation
import XCTest
@testable import Mellow

/// Phase 9 milestone 2 (Simulator integration): the strict shared composition, the Reader / Writer render with C1
/// captions and the shared audio mix, read back from the written MP4. Synthetic fixtures only (no user media, no
/// bundled music assets).
final class ExportRenderTests: XCTestCase {
    private var scratch: URL!
    private var exportsRoot: URL!
    private let projectID = UUID()
    private static let musicID = "a-little-moment"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("export-render-\(UUID().uuidString)", isDirectory: true)
        exportsRoot = scratch.appendingPathComponent("Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("Media"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: scratch) }

    // MARK: Fixtures

    private static let caption = ClipCaption(text: "Mellow 자막", style: .standard, placement: .centre)

    private func t(_ value600: Int64) -> MediaTime { try! MediaTime(value: value600, timescale: 600) }

    private func media(_ name: String, seconds: Int, audio: Bool) async throws {
        try await PreviewMediaFixture.write(.init(width: 180, height: 320, frames: seconds * 30, bgr: (40, 40, 40), audio: audio),
                                            to: scratch.appendingPathComponent("Media/\(name).mov"))
    }

    private func music(seconds: Double) throws -> URL {
        let url = scratch.appendingPathComponent("music.caf")
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000.0, AVNumberOfChannelsKey: 2,
                                       AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frames = AVAudioFrameCount(seconds * 48_000)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
        buffer.frameLength = frames
        for channel in 0..<2 {
            for i in 0..<Int(frames) { buffer.floatChannelData![channel][i] = 0.2 * Float(sin(2 * Double.pi * 880 * Double(i) / 48_000)) }
        }
        try file.write(from: buffer)
        return url
    }

    private func clip(_ name: String, source600: Int64, trimStart600: Int64 = 0, trim600: Int64, captions: [ClipCaption] = [],
                      volume: Int = 100, order: Int) throws -> VlogClip {
        try VlogClip(projectID: projectID, sourceKind: .imported, mediaRelativePath: try RelativeMediaPath("Media/\(name).mov"),
                     sourceDuration: t(source600), trimStart: t(trimStart600), trimDuration: t(trim600), captions: captions,
                     audioVolume: volume, sortOrder: order)
    }

    /// 1.5 s captioned (trimmed from 0.25 s, with sound) | 2 s without a sound track | 1 s with sound at 60 % — 4.5 s.
    private func standardProject(music: Bool = true) async throws -> VlogProject {
        try await media("a", seconds: 2, audio: true)
        try await media("b", seconds: 2, audio: false)
        try await media("c", seconds: 1, audio: true)
        let clips = [try clip("a", source600: 1200, trimStart600: 150, trim600: 900, captions: [Self.caption], order: 0),
                     try clip("b", source600: 1200, trim600: 1200, order: 1),
                     try clip("c", source600: 600, trim600: 600, volume: 60, order: 2)]
        return try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips,
                               music: music ? try ProjectMusic(trackID: Self.musicID, volume: 50) : nil)
    }

    private func service(music: [String: URL] = [:], capacity: Int64? = .max, usage: PreviewMediaUsageRegistry? = nil) -> ExportRenderService {
        var builder = VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch))
        builder.musicResolver = FixedMusicResolver(urls: music)
        builder.peaks = ClipAudioPeakCache()
        return ExportRenderService(store: ExportArtifactStore(root: exportsRoot), builder: builder, usage: usage, capacity: { capacity })
    }

    private func snapshot(_ project: VlogProject) throws -> ExportSnapshot {
        try ExportSnapshot.make(project: project, availability: [:])
    }

    private func operationDirectories() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: exportsRoot.path)) ?? []).sorted()
    }

    private func expectFailure(_ expected: ExportFailure, _ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await body()
            XCTFail("expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? ExportFailure, expected, file: file, line: line)
        }
    }

    // MARK: Output profile

    func testRenderWritesTheApprovedProfile() async throws {
        let project = try await standardProject()
        let artifact = try await service(music: [Self.musicID: try music(seconds: 3)]).render(snapshot(project), progress: { _ in })

        // Only the result and its manifest remain in the operation directory (no `.sb-*`).
        XCTAssertEqual(operationDirectories(), [artifact.operationID.uuidString])
        let files = try FileManager.default.contentsOfDirectory(atPath: artifact.fileURL.deletingLastPathComponent().path).sorted()
        XCTAssertEqual(files, [ExportManifest.fileName, artifact.fileURL.lastPathComponent].sorted())
        XCTAssertTrue(artifact.fileURL.lastPathComponent.hasPrefix("Mellow_"))
        XCTAssertEqual(artifact.fileURL.pathExtension, "mp4")

        let asset = AVURLAsset(url: artifact.fileURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let video = try XCTUnwrap(videoTracks.first)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(audioTracks.count, 1)
        let (size, rate, formats) = try await video.load(.naturalSize, .nominalFrameRate, .formatDescriptions)
        XCTAssertEqual(size, CGSize(width: 1080, height: 1920))
        XCTAssertEqual(rate, 30, accuracy: 0.01)
        let format = try XCTUnwrap(formats.first)
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(format), kCMVideoCodecType_H264)
        let atoms = try XCTUnwrap(CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms) as? [String: Any])
        let avcC = try XCTUnwrap(atoms["avcC"] as? Data)
        XCTAssertEqual(avcC[avcC.startIndex + 1], 100, "H.264 High Profile (profile_idc 100)")
        XCTAssertEqual(CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_ColorPrimaries) as? String,
                       kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String)
        XCTAssertEqual(CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_TransferFunction) as? String,
                       kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String)
        XCTAssertEqual(CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_YCbCrMatrix) as? String,
                       kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String)

        // 135 frames, every one on the 1/30 grid, no duplicates, a keyframe at least every 30 frames.
        let frames = try await Self.videoSamples(asset, track: video)
        XCTAssertEqual(frames.count, 135)
        // Passthrough sample times are media times (an edit list maps them to the presentation, which starts at 0).
        let first = frames.first?.index ?? 0
        XCTAssertEqual(frames.map(\.index), Array(first..<(first + 135)), "consecutive, no drops or duplicates")
        let videoRange = try await video.load(.timeRange)
        XCTAssertEqual(videoRange.start.seconds, 0, accuracy: 0.0001)
        XCTAssertEqual(videoRange.duration.seconds, 4.5, accuracy: 0.0001)
        XCTAssertTrue(frames.allSatisfy(\.onGrid))
        var sinceKey = 0, longestRun = 0
        for frame in frames {
            sinceKey = frame.isSync ? 0 : sinceKey + 1
            longestRun = max(longestRun, sinceKey)
        }
        XCTAssertTrue(frames.first?.isSync ?? false)
        XCTAssertLessThan(longestRun, 30, "keyframe interval ≤ 1 s")

        let audioFormats = try await audioTracks[0].load(.formatDescriptions)
        let audioFormat = try XCTUnwrap(audioFormats.first)
        let asbd = try XCTUnwrap(CMAudioFormatDescriptionGetStreamBasicDescription(audioFormat)?.pointee)
        XCTAssertEqual(asbd.mFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(asbd.mSampleRate, 48_000)
        XCTAssertEqual(asbd.mChannelsPerFrame, 2)
        let dataRate = try await audioTracks[0].load(.estimatedDataRate)
        XCTAssertEqual(Double(dataRate), 192_000, accuracy: 192_000 * 0.15, "constant 192 kbps")

        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 4.5, accuracy: 1.0 / 30)
        let audioRange = try await audioTracks[0].load(.timeRange)
        XCTAssertEqual(audioRange.duration.seconds, 4.5, accuracy: 1.0 / 30, "audio covers the whole video")
        XCTAssertEqual(artifact.manifest.durationSeconds, 4.5, accuracy: 0.001)

        // No location / device metadata.
        let metadata = try await asset.load(.metadata)
        XCTAssertFalse(metadata.contains { $0.commonKey == .commonKeyLocation || $0.commonKey == .commonKeyMake || $0.commonKey == .commonKeyModel })
    }

    /// iPhone 14 Pro device run 2026-12-21 (release-blocking): a 24 fps Clip lost one 1/30 tick in five and stretched
    /// the keyframe gap past 1 s. Mixed 30 / 24 / 25 fps sources must give exactly one frame per 1/30 tick, every
    /// timestamp delta exactly 1/30, a keyframe at least every second, captions on every frame of the captioned slower
    /// Clip (repeated ticks included), and audio covering the whole duration in sync.
    func testMixedFrameRateSourcesFillEveryThirtiethTick() async throws {
        try await PreviewMediaFixture.write(.init(width: 180, height: 320, frameDuration600: 20, frames: 60, bgr: (40, 40, 40), audio: true),
                                            to: scratch.appendingPathComponent("Media/f30.mov"))
        try await PreviewMediaFixture.write(.init(width: 180, height: 320, frameDuration600: 25, frames: 48, bgr: (40, 40, 40), audio: true),
                                            to: scratch.appendingPathComponent("Media/f24.mov"))
        try await PreviewMediaFixture.write(.init(width: 180, height: 320, frameDuration600: 24, frames: 50, bgr: (40, 40, 40), audio: true),
                                            to: scratch.appendingPathComponent("Media/f25.mov"))
        let clips = [try clip("f30", source600: 1200, trim600: 1200, order: 0),
                     try clip("f24", source600: 1200, trim600: 1200, captions: [Self.caption], order: 1),
                     try clip("f25", source600: 1200, trim600: 1200, order: 2)]
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)
        let artifact = try await service().render(snapshot(project), progress: { _ in })

        let asset = AVURLAsset(url: artifact.fileURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let video = try XCTUnwrap(videoTracks.first)
        let frames = try await Self.videoSamples(asset, track: video)
        XCTAssertEqual(frames.count, 180, "round(6 s × 30)")
        XCTAssertTrue(frames.allSatisfy(\.onGrid))
        let first = frames.first?.index ?? 0
        XCTAssertEqual(frames.map(\.index), Array(first..<(first + frames.count)), "every PTS delta is exactly 1/30")
        var sinceKey = 0, longestRun = 0
        for frame in frames {
            sinceKey = frame.isSync ? 0 : sinceKey + 1
            longestRun = max(longestRun, sinceKey)
        }
        XCTAssertTrue(frames.first?.isSync ?? false)
        XCTAssertLessThan(longestRun, 30, "keyframe gap ≤ 1.0 s")
        let rate = try await video.load(.nominalFrameRate)
        XCTAssertEqual(rate, 30, accuracy: 0.01)

        // The captioned 24 fps Clip: the caption is on every tick, the repeated ones included; not on its neighbours.
        let region = ClipCaptionLayout(caption: Self.caption, frameSize: ExportProfile.renderSize).compositingBounds.integral
        for tick in 60..<72 {
            let bright = try await Self.brightPixels(asset, at: (Double(tick) + 0.25) / 30, in: region)
            XCTAssertGreaterThan(bright, 200, "tick \(tick)")
        }
        let before = try await Self.brightPixels(asset, at: (59 + 0.25) / 30, in: region)
        let after = try await Self.brightPixels(asset, at: (120 + 0.25) / 30, in: region)
        XCTAssertEqual(before, 0)
        XCTAssertEqual(after, 0)

        // Audio: the whole duration, each Clip's tone in its own span.
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let audio = try XCTUnwrap(audioTracks.first)
        let audioRange = try await audio.load(.timeRange)
        XCTAssertEqual(audioRange.duration.seconds, 6, accuracy: 1.0 / 30)
        let videoRange = try await video.load(.timeRange)
        XCTAssertEqual(videoRange.duration.seconds, 6, accuracy: 0.0001)
        let samples = try await Self.decodedStereo(asset)
        for (from, to) in [(0.3, 1.7), (2.3, 3.7), (4.3, 5.5)] {
            XCTAssertGreaterThan(Self.rms(samples, from: from, to: to), 0.01, "tone in \(from)–\(to) s")
        }
    }

    func testCaptionIsBurnedIntoItsOwnClipOnly() async throws {
        let project = try await standardProject(music: false)
        let artifact = try await service().render(snapshot(project), progress: { _ in })
        let region = ClipCaptionLayout(caption: Self.caption, frameSize: ExportProfile.renderSize).compositingBounds.integral
        let asset = AVURLAsset(url: artifact.fileURL)
        let captioned = try await Self.brightPixels(asset, at: 0.75, in: region)
        let plain = try await Self.brightPixels(asset, at: 2.5, in: region)
        let firstFrameOfNextClip = try await Self.brightPixels(asset, at: 1.5 + 1.0 / 60, in: region)
        XCTAssertGreaterThan(captioned, 200, "the white caption is in the first Clip's frames")
        XCTAssertEqual(plain, 0, "the background is dark grey and the second Clip has no caption")
        XCTAssertEqual(firstFrameOfNextClip, 0, "the boundary frame belongs to the next Clip")
    }

    func testProjectWithoutAudibleAudioGetsASilentAACTrack() async throws {
        try await media("q", seconds: 2, audio: false)
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: [try clip("q", source600: 1200, trim600: 1200, order: 0)])
        let artifact = try await service().render(snapshot(project), progress: { _ in })
        let asset = AVURLAsset(url: artifact.fileURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(audio.count, 1)
        let range = try await audio[0].load(.timeRange)
        XCTAssertEqual(range.duration.seconds, 2, accuracy: 1.0 / 30)
        let peak = await ClipAudioPeakCache.measure(artifact.fileURL)
        XCTAssertEqual(peak, 0, accuracy: 0.0001, "silence")
    }

    func testClipAudioSurvivesAndTheMutedGapIsSilent() async throws {
        let project = try await standardProject(music: false)
        let artifact = try await service().render(snapshot(project), progress: { _ in })
        let samples = try await Self.decodedStereo(AVURLAsset(url: artifact.fileURL))
        XCTAssertGreaterThan(Self.rms(samples, from: 0.3, to: 1.2), 0.01, "Clip a's tone")
        XCTAssertLessThan(Self.rms(samples, from: 1.8, to: 3.2), 0.001, "Clip b has no sound track")
        XCTAssertGreaterThan(Self.rms(samples, from: 3.7, to: 4.3), 0.005, "Clip c's tone at 60 %")
    }

    /// ADR-057 Revision 3 through the shared plan: the Project's original sound fades out over the last 300 ms in the
    /// export (the snapshot keeps `fadesAtProjectEnd`), with the steady level just before the fade.
    func testClipSoundFadesOutAtTheProjectEnd() async throws {
        let project = try await standardProject(music: false)
        let snapshot = try snapshot(project)
        XCTAssertTrue(snapshot.request.fadesAtProjectEnd, "Export keeps the committed end fade")
        let artifact = try await service().render(snapshot, progress: { _ in })
        let samples = try await Self.decodedStereo(AVURLAsset(url: artifact.fileURL))
        let steady = Self.rms(samples, from: 3.95, to: 4.15)
        let fading = Self.rms(samples, from: 4.3, to: 4.4)
        let tail = Self.rms(samples, from: 4.45, to: 4.5)
        XCTAssertGreaterThan(steady, 0.005)
        XCTAssertLessThan(fading, steady * 0.75, "into the fade")
        XCTAssertLessThan(tail, steady * 0.25, "near silence at the end")
    }

    /// ADR-029 amendment (2026-12-23): clips from 5.0 s up to the 5.2 s ceiling preview and export at full length,
    /// with sound, never clamped back to 5.0 s.
    func testClipsBetweenFiveAndFivePointTwoSecondsExportAtFullLength() async throws {
        for name in ["f0", "f1", "f2"] {
            try await PreviewMediaFixture.write(.init(width: 180, height: 320, frames: 157, bgr: (40, 40, 40), audio: true),
                                                to: scratch.appendingPathComponent("Media/\(name).mov"))
        }
        let clips = [try clip("f0", source600: 3140, trim600: 3000, order: 0),
                     try clip("f1", source600: 3140, trim600: 3060, order: 1),
                     try clip("f2", source600: 3140, trim600: 3120, order: 2)]
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips, music: nil)
        XCTAssertTrue(project.clips[2].effectiveDuration.isSameTime(as: ClipPolicy.maximumDuration))
        let artifact = try await service().render(snapshot(project), progress: { _ in })
        let asset = AVURLAsset(url: artifact.fileURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let duration = try await asset.load(.duration).seconds
        XCTAssertEqual(duration, 15.3, accuracy: 1.0 / 30 + 0.001, "5.0 + 5.1 + 5.2 s")
        let samples = try await Self.decodedStereo(asset)
        XCTAssertGreaterThan(Self.rms(samples, from: 14.6, to: 14.9), 0.005, "the last clip's sound reaches past 5.0 s into it")
    }

    // MARK: Strict inputs

    func testMissingClipMediaFailsExplicitlyAndLeavesNothing() async throws {
        let project = try await standardProject(music: false)
        try FileManager.default.removeItem(at: scratch.appendingPathComponent("Media/b.mov"))
        let usage = PreviewMediaUsageRegistry()
        await expectFailure(.clipMediaMissing(clipID: project.clips[1].id)) {
            _ = try await self.service(usage: usage).render(self.snapshot(project), progress: { _ in })
        }
        XCTAssertEqual(operationDirectories(), [])
        let tokens = await usage.activeTokenCount
        XCTAssertEqual(tokens, 0)
    }

    func testMissingMusicFailsExplicitlyButPreviewStillPlays() async throws {
        let project = try await standardProject(music: true)
        await expectFailure(.musicUnavailable) {
            _ = try await self.service(music: [:]).render(self.snapshot(project), progress: { _ in })
        }
        XCTAssertEqual(operationDirectories(), [])
        // Preview keeps its tolerant behaviour.
        var preview = VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch))
        preview.musicResolver = FixedMusicResolver(urls: [:])
        preview.peaks = ClipAudioPeakCache()
        let built = try await preview.build(try snapshot(project).request)
        XCTAssertTrue(built.audio.isMusicUnavailable)
    }

    func testVideoShorterThanItsSegmentFailsInsteadOfBlackPadding() async throws {
        try await media("s", seconds: 1, audio: false)
        // Metadata claims 2 s; the file has 1 s of video.
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: [try clip("s", source600: 1200, trim600: 1200, order: 0)])
        await expectFailure(.clipVideoIncomplete(clipID: project.clips[0].id)) {
            _ = try await self.service().render(self.snapshot(project), progress: { _ in })
        }
        XCTAssertEqual(operationDirectories(), [])
        var preview = VideoCompositionBuilder(resolver: DirectoryPreviewResolver(root: scratch))
        preview.peaks = ClipAudioPeakCache()
        let built = try await preview.build(try snapshot(project).request)
        XCTAssertEqual(built.timeline.duration.seconds, 2, accuracy: 0.001, "preview still pads (unchanged)")
    }

    // MARK: Storage and cancellation

    func testStoragePrecheckStartsNothing() async throws {
        let project = try await standardProject(music: false)
        let required = try ExportStorageEstimator.requiredBytes(estimatedOutputBytes: ExportStorageEstimator.estimatedOutputBytes(durationSeconds: 4.5))
        await expectFailure(.insufficientStorage(requiredBytes: required, usableBytes: 1_000)) {
            _ = try await self.service(capacity: 1_000).render(self.snapshot(project), progress: { _ in })
        }
        await expectFailure(.storageUnknown) {
            _ = try await self.service(capacity: nil).render(self.snapshot(project), progress: { _ in })
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: exportsRoot.path), "no operation directory was created")
    }

    func testCancelMidRenderRemovesTheOperation() async throws {
        for (index, name) in ["l0", "l1", "l2", "l3"].enumerated() { try await media(name, seconds: 3, audio: index % 2 == 0) }
        let clips = try (0..<4).map { try clip("l\($0)", source600: 1800, trim600: 1800, captions: $0 == 0 ? [Self.caption] : [], order: $0) }
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)
        let usage = PreviewMediaUsageRegistry()
        let service = service(usage: usage)
        let started = expectation(description: "rendering")
        started.assertForOverFulfill = false
        let snapshot = try snapshot(project)
        let task = Task { try await service.render(snapshot, progress: { if $0 > 0.15 { started.fulfill() } }) }
        await fulfillment(of: [started], timeout: 60)
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("expected cancellation")
        } catch {
            XCTAssertEqual(error as? ExportFailure, .cancelled)
        }
        XCTAssertEqual(operationDirectories(), [], "the whole operation directory, partial output and sidecars included, is gone")
        let tokens = await usage.activeTokenCount
        XCTAssertEqual(tokens, 0)
    }

    // MARK: Snapshot

    func testSnapshotBlocksEmptyAndUnavailableProjects() throws {
        let empty = try VlogProject(id: projectID, orientation: .portrait9x16)
        XCTAssertThrowsError(try ExportSnapshot.make(project: empty, availability: [:])) { XCTAssertEqual($0 as? ExportBlockReason, .empty) }
        let clips = [try clip("a", source600: 600, trim600: 600, order: 0)]
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: clips)
        XCTAssertThrowsError(try ExportSnapshot.make(project: project, availability: [clips[0].id: .unavailable(.mediaMissing)])) {
            XCTAssertEqual($0 as? ExportBlockReason, .unavailableClips)
        }
        XCTAssertNoThrow(try ExportSnapshot.make(project: project, availability: [clips[0].id: .available]))
    }

    func testFingerprintFollowsOutputShapingStateOnly() throws {
        let base = try clip("a", source600: 1200, trim600: 600, order: 0)
        let project = try VlogProject(id: projectID, orientation: .portrait9x16, clips: [base])
        let same = try VlogProject(id: projectID, createdAt: .distantPast, orientation: .portrait9x16, clips: [base])
        XCTAssertEqual(ExportSnapshot.fingerprint(of: project), ExportSnapshot.fingerprint(of: same), "timestamps do not count")
        func variant(_ clip: VlogClip, music: ProjectMusic? = nil) throws -> String {
            ExportSnapshot.fingerprint(of: try VlogProject(id: projectID, orientation: .portrait9x16, clips: [clip], music: music))
        }
        let original = ExportSnapshot.fingerprint(of: project)
        XCTAssertNotEqual(try variant(try VlogClip(id: base.id, projectID: projectID, sourceKind: .imported, mediaRelativePath: base.mediaRelativePath,
                                                   sourceDuration: t(1200), trimDuration: t(660), sortOrder: 0)), original, "trim")
        XCTAssertNotEqual(try variant(try VlogClip(id: base.id, projectID: projectID, sourceKind: .imported, mediaRelativePath: base.mediaRelativePath,
                                                   sourceDuration: t(1200), trimDuration: t(600), captions: [Self.caption], sortOrder: 0)), original, "caption")
        XCTAssertNotEqual(try variant(try VlogClip(id: base.id, projectID: projectID, sourceKind: .imported, mediaRelativePath: base.mediaRelativePath,
                                                   sourceDuration: t(1200), trimDuration: t(600), audioVolume: 40, sortOrder: 0)), original, "volume")
        XCTAssertNotEqual(try variant(base, music: try ProjectMusic(trackID: Self.musicID, volume: 50)), original, "music")
        XCTAssertNotEqual(try variant(base, music: try ProjectMusic(trackID: Self.musicID, volume: 50)),
                          try variant(base, music: try ProjectMusic(trackID: Self.musicID, volume: 51)), "music volume")
    }

    // MARK: Read-back helpers

    struct Frame { let index: Int; let onGrid: Bool; let isSync: Bool }

    static func videoSamples(_ asset: AVAsset, track: AVAssetTrack) async throws -> [Frame] {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var frames: [Frame] = []
        while let sample = output.copyNextSampleBuffer() {
            guard CMSampleBufferGetNumSamples(sample) > 0 else { continue }
            let grid = CMSampleBufferGetPresentationTimeStamp(sample).seconds * 30
            let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
            let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
            frames.append(Frame(index: Int(grid.rounded()), onGrid: abs(grid - grid.rounded()) < 1e-6, isSync: !notSync))
        }
        XCTAssertEqual(reader.status, .completed)
        return frames.sorted { $0.index < $1.index }
    }

    /// Pixels brighter than 200 (all channels) inside `region` (top-left frame coordinates) of the frame at `seconds`.
    static func brightPixels(_ asset: AVAsset, at seconds: Double, in region: CGRect) async throws -> Int {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600))
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var count = 0
        for y in max(0, Int(region.minY))..<min(height, Int(region.maxY)) {
            for x in max(0, Int(region.minX))..<min(width, Int(region.maxX)) {
                let i = (y * width + x) * 4
                if pixels[i] > 200, pixels[i + 1] > 200, pixels[i + 2] > 200 { count += 1 }
            }
        }
        return count
    }

    static func decodedStereo(_ asset: AVAsset) async throws -> [Float] {
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: ExportProfile.readerAudioSettings)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var all: [Float] = []
        while let buffer = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let count = CMBlockBufferGetDataLength(block) / 4
            var samples = [Float](repeating: 0, count: count)
            _ = samples.withUnsafeMutableBytes { CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count * 4, destination: $0.baseAddress!) }
            all.append(contentsOf: samples)
        }
        return all
    }

    static func rms(_ stereo: [Float], from: Double, to: Double) -> Double {
        let start = Int(from * 48_000) * 2, end = min(stereo.count, Int(to * 48_000) * 2)
        guard end > start else { return 0 }
        let sum = stereo[start..<end].reduce(0.0) { $0 + Double($1) * Double($1) }
        return (sum / Double(end - start)).squareRoot()
    }
}
