import Observation
import Foundation
import CoreGraphics
#if DEBUG
import OSLog
#endif

enum CameraDuration: Int, CaseIterable { case one = 1, two, three, four, five }

extension CameraDuration {
    /// Discrete stepping shared by the picker's drag snap, side taps and VoiceOver adjustment.
    /// Always clamps to 1s–5s; never produces a fractional or out-of-range duration.
    func advanced(by steps: Int) -> CameraDuration {
        let all = CameraDuration.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[min(max(index + steps, 0), all.count - 1)]
    }
    /// The three-slot window the picker shows: previous, selected, next (nil at the edges).
    var visibleWindow: [CameraDuration?] {
        let all = CameraDuration.allCases
        let index = all.firstIndex(of: self) ?? 0
        return [index > 0 ? all[index - 1] : nil, self, index < all.count - 1 ? all[index + 1] : nil]
    }
    var accessibilityValueText: String { rawValue == 1 ? L("1 second") : L("%lld seconds", rawValue) }
}
/// The app-level camera preference for the selected maximum duration (ADR-029 clarification 2026-11-24). It stores
/// the number of seconds — never a display label — so the choice survives a language change.
@MainActor
protocol CameraDurationPreferenceStoring: AnyObject {
    /// The stored value as written, or nil when nothing is stored (it may be out of range; the model validates).
    func storedDurationSeconds() -> Int?
    func storeDurationSeconds(_ seconds: Int)
}

@MainActor
final class UserDefaultsCameraDurationPreference: CameraDurationPreferenceStoring {
    static let key = "com.mellow.camera.selectedDurationSeconds"
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    func storedDurationSeconds() -> Int? { defaults.object(forKey: Self.key) as? Int }
    func storeDurationSeconds(_ seconds: Int) { defaults.set(seconds, forKey: Self.key) }
}

enum CameraReadiness: Equatable {
    case permissionPending, denied, restricted, preparing, ready, mismatch, unavailable, interrupted, inactive
    /// A capture is in flight (preparing → savingToPhotos). Posture is not re-evaluated until it ends.
    case recording
    case failed(CameraFailure)
}

@MainActor
@Observable
final class CameraModel {
    let projectOrientation: ProjectOrientation
    private(set) var authorization: CameraAuthorization = .notDetermined
    private(set) var sessionState = CameraSessionState()
    /// Raw physical posture as reported, including face up/down, unknown and settling states.
    private(set) var deviceOrientation: CameraDeviceOrientation = .unknown
    /// Last definite posture, preserved while the device is face up/down or a reading settles.
    private(set) var stablePosture: CameraDeviceOrientation?
    /// The last EXPLICIT physical reading — anything the device actually reported (upright, upside down, landscape,
    /// face up, face down), never `.unknown` / `.unstable`. Recording start only (ADR-033 amendment 2026-11-24).
    private(set) var lastExplicitPosture: CameraDeviceOrientation?
    /// Non-nil only during an orientation-reporting restart of the Camera screen (see `beginOrientationTransition`):
    /// the upright Portrait confirmed before the restart, usable for starting a recording until the transition ends.
    private(set) var transitionPosture: CameraDeviceOrientation?
    private(set) var interfaceOrientation: CameraInterfaceOrientation = .unknown
    private(set) var presentation = CameraPreviewPresentation()
    /// The selected maximum duration. Starts from the saved app-level preference when it is one of the supported
    /// 1–5 s presets, otherwise 3 s; every change is saved so the next launch restores it (ADR-029 clarification).
    var selectedDuration: CameraDuration = .three {
        didSet { if selectedDuration != oldValue { durationPreference?.storeDurationSeconds(selectedDuration.rawValue) } }
    }
    private(set) var visible = false
    private(set) var active = false
    private(set) var microphoneAuthorization: MicrophoneAuthorization = .notDetermined
    @ObservationIgnored let service: any CameraCaptureService
    @ObservationIgnored let recording: RecordingCoordinator
    @ObservationIgnored private let microphone: any MicrophoneAuthorizationProviding
    @ObservationIgnored private let orientation: any CameraOrientationSource
    @ObservationIgnored private var lifecycle: Task<Void, Never>?
    @ObservationIgnored private let durationPreference: (any CameraDurationPreferenceStoring)?
    @ObservationIgnored private var transitionExpiry: Task<Void, Never>?
    @ObservationIgnored private var isReportingOrientation = false
    @ObservationIgnored private let transitionGrace: Duration
    /// How long a reporting restart may keep using the Portrait confirmed before it (ADR-033 amendment).
    nonisolated static let orientationTransitionGrace: Duration = .seconds(1)

#if DEBUG
    @ObservationIgnored private let startupLog = OSLog(
        subsystem: Bundle.main.bundleIdentifier ?? "com.example.Mellow",
        category: "CameraStartup"
    )
    @ObservationIgnored private var startupSignpostID: OSSignpostID?
    @ObservationIgnored private var startupStart: DispatchTime?
    @ObservationIgnored private var startupInProgress = false
#endif

    init(
        projectOrientation: ProjectOrientation,
        service: any CameraCaptureService,
        orientation: any CameraOrientationSource,
        recording: RecordingCoordinator,
        microphone: any MicrophoneAuthorizationProviding,
        transitionGrace: Duration = CameraModel.orientationTransitionGrace,
        durationPreference: (any CameraDurationPreferenceStoring)? = nil
    ) {
        self.transitionGrace = transitionGrace
        self.durationPreference = durationPreference
        self.projectOrientation = projectOrientation
        self.service = service
        self.orientation = orientation
        self.recording = recording
        self.microphone = microphone
        authorization = service.authorization
        sessionState = service.state
        // A missing, non-numeric or out-of-range stored value falls back to 3 s (property observers do not run here).
        if let saved = durationPreference?.storedDurationSeconds().flatMap(CameraDuration.init(rawValue:)) { selectedDuration = saved }
        microphoneAuthorization = microphone.authorization
        service.stateDidChange = { [weak self] state in
#if DEBUG
            if let self, self.sessionState.phase != state.phase {
                MellowLog.app.info("Camera phase \(String(describing: self.sessionState.phase), privacy: .public) → \(String(describing: state.phase), privacy: .public)")
            }
#endif
            self?.sessionState = state
            self?.presentation.mirrored = state.position == .front
            self?.reactToSessionChangeWhileRecording(state)
#if DEBUG
            self?.handleStartupCompletion(state)
#endif
        }
    }

    // MARK: - Recording (Phase 4)

    var isRecordingActive: Bool { recording.isActive }
    /// Representative frame of the last successfully saved clip, for the preview tile (session-only,
    /// Phase 4 feedback). Nil until a save succeeds this session.
    var lastRecordingThumbnail: CGImage? { recording.lastThumbnail }
    /// Controls that could destabilise capture are locked for the whole capture lifecycle.
    var controlsLocked: Bool { recording.isActive }
    var isMicrophoneMuted: Bool { microphoneAuthorization != .authorized }
    var shutterEnabled: Bool {
        switch recording.phase {
        case .idle: return readiness == .ready && canStartRecording
        case .recording: return true
        case .preparing, .finishing, .savingToPhotos: return false
        }
    }

    /// Shutter tap: start when idle, request an early stop while recording. No hold-to-record.
    /// Non-personal state for a refused tap's log line: readiness, raw posture, transition exception, session phase.
    private var tapDiagnostics: String {
        "readiness=\(readiness) device=\(deviceOrientation.rawValue) transition=\(transitionPosture != nil) session=\(sessionState.phase)"
    }

    func shutterTapped() async {
        switch recording.phase {
        case .idle:
            // One orientation decision for the enabled state and the tap (ADR-033 amendment 2026-11-24): the
            // posture that enabled the shutter is the one handed to the recording path, so an enabled shutter
            // never refuses silently and a disabled one never starts.
            // Each refusal is logged with its reason (diagnostic only; the decision itself is unchanged).
            guard readiness == .ready else { return recording.noteStartBlocked(.cameraNotReady, tapDiagnostics) }
            guard let posture = recordingStartPosture else { return recording.noteStartBlocked(.postureUnconfirmed, tapDiagnostics) }
            guard posture.matches(projectOrientation) else { return recording.noteStartBlocked(.postureMismatch, tapDiagnostics) }
            await recording.record(maximum: selectedDuration, posture: posture)
        case .recording:
            await recording.requestStop(.userRequested)
        case .preparing, .finishing, .savingToPhotos:
            recording.noteStartBlocked(.captureBusy, tapDiagnostics)
        }
    }

    /// Applies the current microphone authorization to the session while idle only.
    func syncAudio() async {
        microphoneAuthorization = microphone.authorization
        guard !recording.isActive else { return }
        await service.setAudioEnabled(microphoneAuthorization == .authorized)
    }

    /// `mic.slash` control: request when undetermined; denied/restricted are surfaced to the UI.
    enum MicrophoneAction: Equatable { case none, openSettings, showRestricted }
    func microphoneTapped() async -> MicrophoneAction {
        guard !recording.isActive else { return .none }
        switch microphone.authorization {
        case .notDetermined:
            microphoneAuthorization = await microphone.requestAccess()
            await syncAudio()
            return .none
        case .denied: return .openSettings
        case .restricted: return .showRestricted
        case .authorized: return .none
        }
    }

    private func reactToSessionChangeWhileRecording(_ state: CameraSessionState) {
        guard recording.phase == .preparing || recording.phase == .recording else { return }
        switch state.phase {
        case .interrupted, .failed, .unavailable:
            Task { await recording.requestStop(.captureInterrupted) }
        default: break
        }
    }

    var readiness: CameraReadiness {
        guard visible, active else { return .inactive }
        switch authorization {
        case .notDetermined: return .permissionPending
        case .denied: return .denied
        case .restricted: return .restricted
        case .authorized: break
        }
        // During a capture the clip's Portrait is already fixed; posture changes neither stop it
        // nor surface "Rotate your iPhone" until the capture ends (ADR-033).
        if recording.isActive { return .recording }
        switch sessionState.phase {
        case .idle, .preparing, .prepared: return .preparing
        case .failed(let failure): return .failed(failure)
        case .unavailable: return .unavailable
        case .interrupted: return .interrupted
        case .running: return capturePosture.matches(projectOrientation) ? .ready : .mismatch
        }
    }
    /// Posture used for readiness: a definite reading wins, otherwise the last definite posture,
    /// otherwise the interface orientation stands in until the device reports one.
    var capturePosture: CameraDeviceOrientation {
        if deviceOrientation.isDefinite { return deviceOrientation }
        if let stablePosture { return stablePosture }
        return interfaceOrientation.provisionalPosture
    }
    /// The physical posture a NEW recording may start from, or nil (ADR-033 amendment 2026-11-24):
    /// a confirmed physical reading wins; while the reading is `.unknown` / `.unstable`, only an active
    /// reporting-restart transition may stand in with the Portrait confirmed before it. A Portrait interface
    /// alone is never enough, and face up / face down never start a recording.
    var recordingStartPosture: CameraDeviceOrientation? {
        if deviceOrientation.isDefinite { return deviceOrientation }
        if deviceOrientation == .unknown || deviceOrientation == .unstable { return transitionPosture }
        return nil
    }
    var canStartRecording: Bool { recordingStartPosture?.matches(projectOrientation) == true }
    /// The camera is ready but the shutter is disabled only because upright Portrait is not confirmed (face up / down,
    /// unknown or settling). After `postureHintDelay` the screen says "Hold your iPhone upright" (ADR-033 Revision 1).
    var postureHoldsShutter: Bool { isPortraitProject && readiness == .ready && !canStartRecording }
    nonisolated static let postureHintDelay: Duration = .milliseconds(600)
    var canFlip: Bool { visible && active && sessionState.isRunning && sessionState.canSwitch && !recording.isActive }
    var canZoom: Bool { visible && active && sessionState.isRunning && sessionState.position == .rear }
    var isPortraitProject: Bool { projectOrientation == .portrait9x16 }

    func enter(active: Bool) {
        visible = true
        setActive(active)
    }
    func leave() {
        visible = false
        #if DEBUG
        stopStartupMeasurementIfNeeded()
        #endif
        stopOrientationReporting()
        if recording.isActive { Task { await recording.requestStop(.appInactive) } }
        reconcile()
    }
    func setActive(_ value: Bool) {
        active = value
        if visible && active {
#if DEBUG
            beginStartupMeasurement()
#endif
            if !isReportingOrientation {
                isReportingOrientation = true
                beginOrientationTransition()
            }
            orientation.start { [weak self] in self?.receivePosture($0) }
        } else {
            #if DEBUG
            stopStartupMeasurementIfNeeded()
            #endif
            stopOrientationReporting()
            // Never record in the background: finalize now, save if ≥ 1.0s, else discard.
            if recording.isActive { Task { await recording.requestStop(.appInactive) } }
        }
        reconcile()
    }
    func retry() { reconcile() }
    private func receivePosture(_ posture: CameraDeviceOrientation) {
        deviceOrientation = posture
        if posture.isDefinite { stablePosture = posture }
        // Any explicit reading ends the transition exception at once: upright Portrait takes over as a confirmed
        // reading, and face up / face down / landscape / upside down clear it. `.unknown` / `.unstable` neither
        // end nor extend it — its deadline was fixed when it began.
        if posture != .unknown && posture != .unstable {
            lastExplicitPosture = posture
            endOrientationTransition()
        }
    }

    // MARK: - Orientation transition exception (ADR-033 amendment 2026-11-24)

    /// STARTS the exception: orientation reporting is (re)started because the Camera screen became visible and
    /// active again — returning from Projects, or the app returning to the foreground — and the last explicit
    /// physical reading before reporting stopped was upright Portrait. The restarted source reports `.unknown` /
    /// `.unstable` until its next sample; during that gap the earlier Portrait may start a recording.
    /// ENDS, whichever comes first: the first explicit reading (`receivePosture`), `transitionGrace` after it
    /// began (a fixed deadline that further `.unknown` readings do not move), or reporting stopping again.
    private func beginOrientationTransition() {
        endOrientationTransition()
        guard lastExplicitPosture == .portrait else { return }
        transitionPosture = .portrait
        let grace = transitionGrace
        transitionExpiry = Task { [weak self] in
            do { try await Task.sleep(for: grace) } catch { return }
            self?.transitionPosture = nil
        }
    }

    private func endOrientationTransition() {
        transitionExpiry?.cancel()
        transitionExpiry = nil
        transitionPosture = nil
    }

    private func stopOrientationReporting() {
        orientation.stop()
        isReportingOrientation = false
        endOrientationTransition()
    }
    func updateInterface(_ value: CameraInterfaceOrientation) {
        interfaceOrientation = value
        if let angle = value.previewAngle { presentation.angle = angle }
    }
    func flip() async {
        guard canFlip else { return }
        await service.switchCamera()
    }
    func zoom(to factor: Double) async {
        guard canZoom else { return }
        await service.setZoom(CameraZoomPolicy.clamp(factor))
    }
    func waitForLifecycle() async { await lifecycle?.value }

    private func reconcile() {
        let previous = lifecycle
        // Popping the destination destroys this model, so the stop path must not depend on it still
        // being alive: otherwise the shared session keeps running after leaving Camera, and the next
        // entry attaches a new preview layer to a live session and stalls before it is usable.
        let service = self.service
        lifecycle = Task { [weak self] in
            await previous?.value
            guard let self, self.visible, self.active else { await service.stop(); return }
            authorization = await service.resolveAuthorization()
            guard visible && active else { await service.stop(); return }
            guard authorization == .authorized else { await service.stop(); return }
            await service.prepare()
            guard visible && active else { await service.stop(); return }
            // Optional audio follows the current microphone authorization; idle-only by construction.
            await syncAudio()
            // Preparation failure remains authoritative; orientation cannot overwrite it.
            guard service.state.phase == .prepared || service.state.phase == .running else { return }
            await service.start()
        }
    }

#if DEBUG
    private func beginStartupMeasurement() {
        guard !startupInProgress else { return }
        startupInProgress = true
        startupSignpostID = OSSignpostID(log: startupLog)
        startupStart = DispatchTime.now()
        if let signpostID = startupSignpostID {
            os_signpost(.begin, log: startupLog, name: "camera-startup", signpostID: signpostID, "project=%{public}s", projectOrientation.rawValue)
        }
    }

    private func handleStartupCompletion(_ state: CameraSessionState) {
        guard startupInProgress else { return }
        guard let signpostID = startupSignpostID, let start = startupStart else { return }
        guard state.phase == .running else { return }
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
        os_signpost(
            .end,
            log: startupLog,
            name: "camera-startup",
            signpostID: signpostID,
            "duration_ms=%{public}.1f",
            elapsed
        )
        // This endpoint is AVCaptureSession.isRunning, NOT a rendered frame. There is no public
        // first-frame callback on AVCaptureVideoPreviewLayer, so it is named for what it measures.
        MellowLog.app.info("Camera session-running latency \(elapsed, privacy: .public) ms (not visible-frame)")
        startupSignpostID = nil
        startupStart = nil
        startupInProgress = false
    }

    private func stopStartupMeasurementIfNeeded() {
        guard startupInProgress else { return }
        if let signpostID = startupSignpostID {
            os_signpost(
                .event,
                log: startupLog,
                name: "camera-startup",
                signpostID: signpostID,
                "status=%{public}s",
                "canceled"
            )
        }
        startupSignpostID = nil
        startupStart = nil
        startupInProgress = false
    }
#endif
}
