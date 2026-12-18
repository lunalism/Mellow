#if DEBUG
import AVFoundation
import CoreGraphics
import Foundation

/// Deterministic stand-ins for the Phase 5 composition boundaries. Shared by unit tests and the
/// opted-in simulator UI tests; never compiled into release.

/// Writes tiny real H.264 QuickTime files so validation / materialization run against actual media.
enum FixtureVideoWriter {
    enum Pattern {
        /// Alternating mid / dark grey frames.
        case alternatingGray
        /// A different saturated colour every second, brighter towards the end of each second: neighbouring filmstrip
        /// cells differ visibly and none looks like the empty-cell placeholder (ADR-058 filmstrip regression tests).
        case timeColors
    }

    /// Solid-colour frames at `size` for `seconds` at `fps` (default 30), no audio. Portrait when height > width.
    /// 60 fps makes a normalization-required (frame-rate) source for Phase 6 tests.
    static func write(to url: URL, size: CGSize = CGSize(width: 540, height: 960), seconds: Double = 2, fps: Int32 = 30,
                      pattern: Pattern = .alternatingGray) async throws {
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height)
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height)
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        let frames = Int((seconds * Double(fps)).rounded())
        for frame in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            guard let pool = adaptor.pixelBufferPool else { throw CocoaError(.fileWriteUnknown) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { throw CocoaError(.fileWriteUnknown) }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                switch pattern {
                case .alternatingGray:
                    memset(base, frame % 2 == 0 ? 0x80 : 0x40, CVPixelBufferGetDataSize(buffer))
                case .timeColors:
                    fillTimeColor(base, buffer: buffer, frame: frame, fps: Int(fps))
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    /// BGRA: the colour of second `frame / fps` from a six-colour wheel, 60 % → 100 % bright within the second.
    static func timeColor(frame: Int, fps: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
        let wheel: [(Double, Double, Double)] = [(1, 0.25, 0.2), (0.2, 0.85, 0.3), (0.25, 0.45, 1), (1, 0.85, 0.2), (0.85, 0.3, 1), (0.2, 0.9, 0.95)]
        let base = wheel[(frame / max(fps, 1)) % wheel.count]
        let light = 0.6 + 0.4 * Double(frame % max(fps, 1)) / Double(max(fps, 1))
        return (UInt8(base.0 * light * 255), UInt8(base.1 * light * 255), UInt8(base.2 * light * 255))
    }

    private static func fillTimeColor(_ base: UnsafeMutableRawPointer, buffer: CVPixelBuffer, frame: Int, fps: Int) {
        let color = timeColor(frame: frame, fps: fps)
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer), stride = CVPixelBufferGetBytesPerRow(buffer)
        let row = base.assumingMemoryBound(to: UInt8.self)
        for x in 0..<width {
            row[x * 4] = color.b
            row[x * 4 + 1] = color.g
            row[x * 4 + 2] = color.r
            row[x * 4 + 3] = 255
        }
        for y in 1..<height { memcpy(base + y * stride, base, width * 4) }
    }

    /// Bytes that are not a media container at all.
    static func writeCorrupt(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 31) }).write(to: url)
    }
}

/// Copies prepared fixture files into the workspace (proving the picker's temporary can vanish
/// afterwards) or reports cancel / failure.
@MainActor
final class FakeProjectMediaSelector: ProjectMediaSelecting {
    enum Script { case cancel, fixtures([URL]), fail }
    var script: Script
    /// Lets the UI-test harness generate fixture media after launch without racing the first tap.
    var pendingScript: Task<Script, Never>?
    private(set) var selectionCount = 0

    init(script: Script) { self.script = script }

    /// Every pre-copy admission the fake performed: the incoming byte size it asked for.
    private(set) var admittedBytes: [Int64] = []
    /// The selection limit each session was asked for (nil = unlimited), in call order.
    private(set) var selectionLimits: [Int?] = []

    func selectVideos(into workspace: ProjectMediaWorkspace, store: any ProjectMediaStoring, admission: any ProjectStorageGating) async -> ProjectMediaSelectionOutcome {
        await selectVideos(into: workspace, store: store, admission: admission, selectionLimit: nil)
    }

    /// The scripted fixtures are returned as-is whatever the limit: a Replace test that scripts two
    /// fixtures proves the MODEL refuses the cardinality, not the fake.
    func selectVideos(into workspace: ProjectMediaWorkspace, store: any ProjectMediaStoring, admission: any ProjectStorageGating, selectionLimit: Int?) async -> ProjectMediaSelectionOutcome {
        selectionCount += 1
        selectionLimits.append(selectionLimit)
        if let pendingScript {
            script = await pendingScript.value
            self.pendingScript = nil
        }
        switch script {
        case .cancel: return .cancelled
        case .fail: return .failed
        case .fixtures(let urls):
            var sources: [SelectedVideoSource] = []
            for fixture in urls {
                // Same sequence as the production bridge: size (unknown refuses) → C0 admission → first Mellow-owned copy
                // → adopt (whose C0a refusal is a storage outcome too).
                guard let incoming = ImportCopyAdmission.sourceByteCount(of: fixture) else { return .insufficientStorage }
                admittedBytes.append(incoming)
                if case .insufficient = await admission.check(additionalBytes: incoming) { return .insufficientStorage }
                let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
                do {
                    try FileManager.default.copyItem(at: fixture, to: temp)
                    let adopted = try await store.adopt(temp, into: workspace)
                    let bytes = (try? adopted.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                    sources.append(SelectedVideoSource(url: adopted, byteCount: bytes))
                } catch is ProjectMediaAdmissionRefused {
                    try? FileManager.default.removeItem(at: temp)
                    return .insufficientStorage
                } catch {
                    try? FileManager.default.removeItem(at: temp)
                    return .failed
                }
            }
            return .selected(sources)
        }
    }
}

@MainActor
final class FakeProjectMediaInspector: ProjectMediaInspecting {
    var nextInfo: ProjectMediaInfo
    private(set) var inspected: [URL] = []
    init(_ info: ProjectMediaInfo) { nextInfo = info }
    func inspect(_ url: URL) async -> ProjectMediaInfo {
        inspected.append(url)
        return nextInfo
    }
}

struct FakeProjectStorageGate: ProjectStorageGating {
    var verdict: ProjectStorageVerdict = .sufficient
    func check(additionalBytes: Int64) async -> ProjectStorageVerdict { verdict }
}

/// Records every check and answers from a scripted capacity sequence (last value repeats), so tests
/// can prove sequential per-file admission and that capacity is re-queried each time.
@MainActor
final class ScriptedCapacityGate: ProjectStorageGating {
    private(set) var checks: [Int64] = []
    private var capacities: [Int64]
    let safetyReserveBytes: Int64
    init(capacities: [Int64], safetyReserveBytes: Int64 = ProjectCompositionPolicy.materializationSafetyReserveBytes) {
        self.capacities = capacities
        self.safetyReserveBytes = safetyReserveBytes
    }
    func check(additionalBytes: Int64) async -> ProjectStorageVerdict {
        checks.append(additionalBytes)
        let usable = capacities.count > 1 ? capacities.removeFirst() : (capacities.first ?? 0)
        let required = VolumeProjectStorageGate.requiredBytes(additionalBytes: additionalBytes, safetyReserveBytes: safetyReserveBytes)
        return usable >= required ? .sufficient : .insufficient(requiredBytes: required, usableBytes: usable)
    }
}

extension ProjectMediaInfo {
    /// A Phase-5-ready portrait 1080p / 30 fps / SDR clip of `seconds`.
    static func ready(seconds: TimeInterval = 2) -> ProjectMediaInfo {
        ProjectMediaInfo(isReadable: true, hasVideoTrack: true, hasAudioTrack: true, duration: seconds, presentationSize: CGSize(width: 1080, height: 1920), nominalFrameRate: 30, isHDR: false)
    }
}
#endif

#if DEBUG
extension ProjectCompositionCoordinator {
    /// Lookup-only coordinator for tests that never compose (composition dependencies are inert).
    @MainActor
    static func readOnlyForTests(repository: any ProjectRepository) -> ProjectCompositionCoordinator {
        ProjectCompositionCoordinator(
            repository: repository,
            mediaStore: ProjectMediaStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("ReadOnly-\(UUID().uuidString)")),
            validator: Phase5ReadyMediaValidator(inspector: FakeProjectMediaInspector(.ready())),
            storage: FakeProjectStorageGate(verdict: .sufficient),
            lifecycle: ProjectLifecycleOperationGate()
        )
    }
}

/// `-uiTestNormalizerMidWrite=hold:<frames>:<ms>` / `fail:<frames>` (DEBUG only): acts once per launch, on the first
/// normalization item whose real writer has ACCEPTED `<frames>` video frames (`.sampleAppended` is reported only after
/// `AVAssetWriterInput.append` returned true). `hold` keeps that item's video queue waiting for up to `<ms>` (≤ 60 s),
/// released early by the run's termination, so a process kill can land while the output is mid-write; `fail` makes the
/// next video append fail, so the real normalizer cleans up and its failure is reported as a SIMULATED out-of-space error.
struct UITestMidWriteControl: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        case hold(milliseconds: Int)
        case fail
    }

    static let key = "-uiTestNormalizerMidWrite="
    static let maximumHoldMilliseconds = 60_000

    let frames: Int
    let mode: Mode

    /// nil when the argument is absent or malformed (a malformed one never activates anything).
    init?(arguments: [String]) {
        guard let raw = arguments.first(where: { $0.hasPrefix(Self.key) })?.dropFirst(Self.key.count) else { return nil }
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count >= 2, let frames = Int(parts[1]), frames > 0 else { return nil }
        switch (parts[0], parts.count) {
        case ("hold", 3):
            guard let milliseconds = Int(parts[2]), (1...Self.maximumHoldMilliseconds).contains(milliseconds) else { return nil }
            mode = .hold(milliseconds: milliseconds)
        case ("fail", 2):
            mode = .fail
        default:
            return nil
        }
        self.frames = frames
    }

    var summary: String {
        switch mode {
        case .hold(let milliseconds): return "hold:\(frames):\(milliseconds)"
        case .fail: return "fail:\(frames)"
        }
    }

    /// True when the argument is present but not usable (so the launch log can say it was ignored).
    static func isMalformed(in arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix(key) } && UITestMidWriteControl(arguments: arguments) == nil
    }
}

/// UI-test normalizer (DEBUG only): the REAL normalizer, optionally held for `-uiTestNormalizerDelay=<ms>` before each
/// item (so the Preparation Sheet is observable and cancellable), failing its first `-uiTestNormalizerFailures=<n>`
/// items (so the R4 §3 Retry path can be driven), and driven once per launch by `UITestMidWriteControl`. Progress is
/// the real normalizer's.
struct UITestScriptedNormalizer: WorkingMediaNormalizing {
    private final class Failures: @unchecked Sendable {
        private let lock = NSLock()
        private var remaining: Int
        init(_ count: Int) { remaining = count }
        func take() -> Bool { lock.lock(); defer { lock.unlock() }; guard remaining > 0 else { return false }; remaining -= 1; return true }
    }

    /// Launch-wide mid-write state, shared by every copy of this normalizer (one-shot across all flows). Internal so a
    /// test can read what the control observed; nothing in the app reads it.
    final class MidWriteState: @unchecked Sendable {
        enum HoldRelease: Equatable, Sendable { case timeout, terminated }
        struct Trigger: Equatable, Sendable {
            let mode: UITestMidWriteControl.Mode
            let videoFramesAccepted: Int
            let outputLogicalBytes: Int64?
            let outputAllocatedBytes: Int64?
        }

        private let lock = NSLock()
        private var claimed = false
        private var _trigger: Trigger?
        private var _holdActive = false
        private var _holdRelease: HoldRelease?

        var trigger: Trigger? { lock.withLock { _trigger } }
        var holdActive: Bool { lock.withLock { _holdActive } }
        var holdRelease: HoldRelease? { lock.withLock { _holdRelease } }

        /// The single claim per launch: true exactly once.
        func claim() -> Bool { lock.withLock { guard !claimed else { return false }; claimed = true; return true } }
        func record(_ trigger: Trigger) { lock.withLock { _trigger = trigger } }
        func setHoldActive(_ active: Bool, release: HoldRelease? = nil) {
            lock.withLock { _holdActive = active; if let release { _holdRelease = release } }
        }
    }

    /// Per-item observations of one normalization run (the hooks are called from the run's stream queues and from
    /// whichever thread terminates it).
    private final class MidWriteRun: @unchecked Sendable {
        private let lock = NSLock()
        private var _videoFramesAccepted = 0
        private var _terminated = false
        private var _injected = false

        var videoFramesAccepted: Int { lock.withLock { _videoFramesAccepted } }
        var terminated: Bool { lock.withLock { _terminated } }
        var injected: Bool { lock.withLock { _injected } }
        func accepted(_ count: Int) { lock.withLock { _videoFramesAccepted = count } }
        func markTerminated() { lock.withLock { _terminated = true } }
        func markInjected() { lock.withLock { _injected = true } }
    }

    static let holdPollInterval: TimeInterval = 0.05

    private let inner = AVFoundationWorkingMediaNormalizer()
    private let delay: Duration
    private let failures: Failures
    let midWrite: UITestMidWriteControl?
    let midWriteState = MidWriteState()

    init(arguments: [String]) {
        func value(_ key: String) -> Int {
            arguments.first { $0.hasPrefix(key) }.flatMap { Int($0.replacingOccurrences(of: key, with: "")) } ?? 0
        }
        delay = .milliseconds(value("-uiTestNormalizerDelay="))
        failures = Failures(value("-uiTestNormalizerFailures="))
        midWrite = UITestMidWriteControl(arguments: arguments)
    }

    func normalize(sourceURL: URL, destinationURL: URL, plan: WorkingMediaNormalizationPlan) async throws -> WorkingMediaNormalizationResult {
        try await normalize(sourceURL: sourceURL, destinationURL: destinationURL, plan: plan, progress: nil)
    }

    func normalize(sourceURL: URL, destinationURL: URL, plan: WorkingMediaNormalizationPlan,
                   progress: (@Sendable (Double) -> Void)?) async throws -> WorkingMediaNormalizationResult {
        try await Task.sleep(for: delay)
        if failures.take() {
            MellowLog.app.info("UI-test normalizer failure injected before the item's output (simulated, not an environmental failure)")
            throw WorkingMediaNormalizationError.writerFailed(domain: "UITest", code: 1)
        }
        guard let midWrite else {
            return try await inner.normalize(sourceURL: sourceURL, destinationURL: destinationURL, plan: plan, progress: progress)
        }
        let run = MidWriteRun()
        let state = midWriteState
        let hooks = WorkingMediaNormalizerHooks(
            observe: { stage in
                switch stage {
                case .terminated:
                    // `terminate` reports this before it releases the streams and before `abort()` waits for the stream
                    // queues, so a hold sees it within one poll interval and the queue drains.
                    run.markTerminated()
                case .sampleAppended(.video, let count):
                    run.accepted(count)
                    guard case .hold(let milliseconds) = midWrite.mode, count == midWrite.frames, state.claim() else { return }
                    let trigger = Self.trigger(midWrite.mode, accepted: count, output: destinationURL)
                    state.record(trigger)
                    MellowLog.app.info("UI-test mid-write point: mode=hold videoFramesAccepted=\(count, privacy: .public) outputLogical=\(trigger.outputLogicalBytes ?? -1, privacy: .public) outputAllocated=\(trigger.outputAllocatedBytes ?? -1, privacy: .public) holdMs=\(milliseconds, privacy: .public)")
                    Self.hold(milliseconds: milliseconds, run: run, state: state)
                default:
                    break
                }
            },
            injectFault: { fault in
                // Only the next video append after `frames` accepted ones, once per launch.
                guard fault == .append(.video), case .fail = midWrite.mode,
                      !run.injected, run.videoFramesAccepted >= midWrite.frames, state.claim() else { return false }
                run.markInjected()
                let trigger = Self.trigger(midWrite.mode, accepted: run.videoFramesAccepted, output: destinationURL)
                state.record(trigger)
                MellowLog.app.info("UI-test mid-write point: mode=fail videoFramesAccepted=\(trigger.videoFramesAccepted, privacy: .public) outputLogical=\(trigger.outputLogicalBytes ?? -1, privacy: .public) outputAllocated=\(trigger.outputAllocatedBytes ?? -1, privacy: .public) — injecting a SIMULATED out-of-space failure (not an OS write failure)")
                return true
            })
        do {
            return try await AVFoundationWorkingMediaNormalizer(hooks: hooks)
                .normalize(sourceURL: sourceURL, destinationURL: destinationURL, plan: plan, progress: progress)
        } catch let error as WorkingMediaNormalizationError {
            // Relabel ONLY the failure this control caused: our injected video append, which the real normalizer reports
            // with the writer's own error — nil for an injected fault, hence "AVFoundation" / 0. A writer that carried a
            // real error, a cleanup failure or any other outcome is rethrown unchanged.
            if run.injected, case .appendFailed(.video, "AVFoundation", 0) = error {
                MellowLog.app.info("UI-test mid-write failure reported as NSPOSIXErrorDomain ENOSPC (simulated, not an OS write failure)")
                throw WorkingMediaNormalizationError.appendFailed(.video, domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
            }
            throw error
        }
    }

    /// Waits on the calling stream queue, in short slices, until `milliseconds` pass or the run terminates.
    private static func hold(milliseconds: Int, run: MidWriteRun, state: MidWriteState) {
        let clock = ContinuousClock()
        let start = clock.now
        let deadline = start.advanced(by: .milliseconds(milliseconds))
        state.setHoldActive(true)
        while !run.terminated && clock.now < deadline { Thread.sleep(forTimeInterval: holdPollInterval) }
        let release: MidWriteState.HoldRelease = run.terminated ? .terminated : .timeout
        state.setHoldActive(false, release: release)
        let elapsed = start.duration(to: clock.now).components
        let elapsedMs = elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000
        MellowLog.app.info("UI-test mid-write hold released: reason=\(release == .terminated ? "terminated" : "timeout", privacy: .public) afterMs=\(elapsedMs, privacy: .public)")
    }

    /// Sizes of the in-progress output, read fresh (no cached resource values). nil when unreadable.
    private static func trigger(_ mode: UITestMidWriteControl.Mode, accepted: Int, output: URL) -> MidWriteState.Trigger {
        var fresh = output
        fresh.removeAllCachedResourceValues()
        let values = try? fresh.resourceValues(forKeys: [.fileSizeKey, .totalFileAllocatedSizeKey])
        return MidWriteState.Trigger(mode: mode, videoFramesAccepted: accepted,
                                     outputLogicalBytes: values?.fileSize.map(Int64.init),
                                     outputAllocatedBytes: values?.totalFileAllocatedSize.map(Int64.init))
    }

    static func isRequested(by arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix("-uiTestNormalizerDelay=") || $0.hasPrefix("-uiTestNormalizerFailures=") }
            || UITestMidWriteControl(arguments: arguments) != nil
    }
}

/// Physical-device capacity control (DEBUG only), `-uiTestImportCapacityShortage=c1:<n>,cr:<n>`: the first n checks at
/// 050-C C1 (first-attempt admission) and / or CR (Retry admission) in this process see 0 usable bytes, so the
/// ordinary insufficient-capacity handling runs. Every other check, and every check after the n, reads real capacity.
/// A simulated capacity-check outcome only — never an actual disk exhaustion or an out-of-space write failure.
@MainActor
final class UITestImportCapacityScript {
    private var remaining: [ImportAttemptBoundary: Int]

    init?(arguments: [String]) {
        let key = "-uiTestImportCapacityShortage="
        guard let raw = arguments.first(where: { $0.hasPrefix(key) })?.dropFirst(key.count) else { return nil }
        var remaining: [ImportAttemptBoundary: Int] = [:]
        for entry in raw.split(separator: ",") {
            let parts = entry.split(separator: ":")
            guard parts.count == 2, let count = Int(parts[1]), count > 0 else { continue }
            switch parts[0] {
            case "c1": remaining[.c1BeforePreparation] = count
            case "cr": remaining[.crBeforeRetry] = count
            default: continue   // C0 / C0a / C2 / C3 are not overridable by this control
            }
        }
        guard !remaining.isEmpty else { return nil }
        self.remaining = remaining
    }

    /// 0 for a scripted check (consuming it), nil to read real capacity.
    func override(at boundary: ImportAttemptBoundary) -> Int64? {
        guard let count = remaining[boundary], count > 0 else { return nil }
        remaining[boundary] = count - 1
        MellowLog.app.info("UI-test capacity override boundary=\(String(describing: boundary), privacy: .public) usable=0 (simulated)")
        return 0
    }
}

/// The physical-device failure controls for the production real-picker flows (Select Clips, Editor Add / Replace):
/// nil unless `-uiTestNormalizerFailures=` / `-uiTestNormalizerDelay=`, a valid `-uiTestNormalizerMidWrite=` or `-uiTestImportCapacityShortage=` is present.
/// One instance per launch, shared by every flow, so each scripted count is consumed once per process.
@MainActor
struct UITestDeviceImportControls {
    /// Internal (not private) so a test can prove every service shares its one failure counter.
    let normalizer: UITestScriptedNormalizer?
    private let capacity: UITestImportCapacityScript?

    init?(arguments: [String]) {
        if UITestMidWriteControl.isMalformed(in: arguments) {
            MellowLog.app.error("UI-test mid-write control ignored: malformed \(UITestMidWriteControl.key, privacy: .public) argument")
        }
        let normalizer = UITestScriptedNormalizer.isRequested(by: arguments) ? UITestScriptedNormalizer(arguments: arguments) : nil
        let capacity = UITestImportCapacityScript(arguments: arguments)
        guard normalizer != nil || capacity != nil else { return nil }
        let flags = (normalizer: normalizer != nil, capacity: capacity != nil)
        let midWrite = normalizer?.midWrite?.summary ?? "none"
        MellowLog.app.info("UI-test device import controls active: normalizer=\(flags.normalizer, privacy: .public) capacity=\(flags.capacity, privacy: .public) midWrite=\(midWrite, privacy: .public)")
        self.normalizer = normalizer
        self.capacity = capacity
    }

    func services(repository: any ProjectRepository, store: ProjectMediaStore, lifecycle: ProjectLifecycleOperationGate) -> ImportFlowServices {
        let services = AppEnvironment.makeImportFlowServices(repository: repository, store: store, lifecycle: lifecycle,
                                                             normalizer: normalizer ?? AVFoundationWorkingMediaNormalizer())
        attachCapacityOverride(to: services)
        return services
    }

    /// Attaches the `-uiTestImportCapacityShortage=` script (when present) to these services' attempt coordinator.
    /// Also used by the `-uiTestProjectsEntry` simulator route, whose services are built with fixture selection and
    /// the scripted normalizer rather than through `services(repository:store:lifecycle:)`.
    func attachCapacityOverride(to services: ImportFlowServices) {
        guard let capacity else { return }
        guard let coordinator = services.attempts as? ImportAttemptCoordinator else {
            preconditionFailure("UI-test capacity control requires the production ImportAttemptCoordinator")
        }
        coordinator.debugCapacityOverride = { capacity.override(at: $0) }
    }
}
/// The one gate for destructive UI-test setup and synthetic project seeding (DEBUG only): clearing the project store,
/// the orientation seeds (`-uiTestSeedPortrait` / `-uiTestSeedLandscape`), the synthetic editor seed
/// (`-uiTestSeedEditorProject`) and the scripted Projects route (`-uiTestProjectsEntry`, which starts from an empty store). All of it is allowed only in a Simulator build launched with the explicit `-uiTestCamera`
/// UI-test argument. A physical device is always refused, whatever the arguments, so its saved Projects and media are
/// never cleared by UI-test setup. Read-only routes, real-media import and the explicitly scoped device fixtures
/// (`-uiTestRemoveActiveClipMedia=` with its Project scope, `-uiTestRemoveNoncanonicalFixtures`) do not use this gate.
enum UITestDestructiveSetupGate {
    static let uiTestLaunchArgument = "-uiTestCamera"

    static var isSimulatorBuild: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static func allows(arguments: [String], isSimulator: Bool = isSimulatorBuild) -> Bool {
        isSimulator && arguments.contains(uiTestLaunchArgument)
    }
}

/// The scope decision of the `-uiTestRemoveActiveClipMedia=<clipUUID>` physical-review fixture (DEBUG only): removal is
/// permitted only when `-uiTestRemoveActiveClipMediaProject=<projectUUID>` names the Project that holds the Clip as an
/// ACTIVE Clip at exactly its canonical committed path. Decides only; the caller performs the existing removal.
enum UITestActiveClipMediaRemoval: Equatable {
    enum Refusal: Equatable { case invalidClipArgument, missingProjectScope, notAnActiveClip, notInNamedProject, nonCanonicalPath }

    static let clipKey = "-uiTestRemoveActiveClipMedia="
    static let projectKey = "-uiTestRemoveActiveClipMediaProject="

    case remove(path: RelativeMediaPath, projectID: UUID, clipID: UUID)
    case refused(Refusal, clipLabel: String)

    static func decide(arguments: [String], projects: [VlogProject]) -> UITestActiveClipMediaRemoval {
        func value(_ key: String) -> UUID? {
            arguments.first { $0.hasPrefix(key) }.flatMap { UUID(uuidString: String($0.dropFirst(key.count))) }
        }
        guard let clipID = value(clipKey) else { return .refused(.invalidClipArgument, clipLabel: "-") }
        let label = String(clipID.uuidString.prefix(8))
        guard let scope = value(projectKey) else { return .refused(.missingProjectScope, clipLabel: label) }
        guard let project = projects.first(where: { $0.clips.contains { $0.id == clipID } }),
              let clip = project.clips.first(where: { $0.id == clipID }) else { return .refused(.notAnActiveClip, clipLabel: label) }
        guard project.id == scope else { return .refused(.notInNamedProject, clipLabel: label) }
        guard let canonical = try? ProjectMediaStore.committedMediaPath(projectID: project.id, clipID: clipID),
              clip.mediaRelativePath == canonical else { return .refused(.nonCanonicalPath, clipLabel: label) }
        return .remove(path: canonical, projectID: project.id, clipID: clipID)
    }
}
#endif
