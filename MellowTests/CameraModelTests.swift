import XCTest
@testable import Mellow

@MainActor
final class CameraModelTests: XCTestCase {
    private func make(_ service: FakeCameraCaptureService? = nil,
                      project: ProjectOrientation = .portrait9x16,
                      posture: CameraDeviceOrientation = .portrait,
                      grace: Duration = CameraModel.orientationTransitionGrace) -> (CameraModel, FakeCameraOrientationSource) {
        let source = FakeCameraOrientationSource(posture)
        let camera = service ?? FakeCameraCaptureService()
        let recording = RecordingCoordinator(
            service: camera,
            staging: RecordingStagingStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("CameraModelTests-\(UUID().uuidString)")),
            photos: FakePhotosLibrarySaver(),
            inspector: FakeRecordingMediaInspector(),
            thumbnails: FakeRecordingThumbnailGenerator(),
            haptics: FakeCompletionHaptic(),
            backgroundTasks: ImmediateBackgroundTaskRunner()
        )
        let model = CameraModel(projectOrientation: project, service: camera, orientation: source,
                                recording: recording, microphone: FakeMicrophoneAuthorization(), transitionGrace: grace)
        return (model, source)
    }

    func testAuthorizationStatesAndOrdering() async {
        for authorization in CameraAuthorization.allCases {
            let service = FakeCameraCaptureService(authorization: authorization)
            let (model, _) = make(service)
            model.enter(active: true)
            await model.waitForLifecycle()
            if authorization == .denied || authorization == .restricted {
                XCTAssertEqual(model.readiness, authorization == .denied ? .denied : .restricted)
                XCTAssertEqual(service.calls, ["authorize", "stop"])
                XCTAssertFalse(model.canFlip)
            } else {
                XCTAssertEqual(service.calls, ["authorize", "prepare", "audioOn", "start"])
                XCTAssertEqual(model.readiness, .ready)
            }
            model.leave(); await model.waitForLifecycle()
        }
    }
    func testPendingPermissionDoesNotConfigureBeforeActualResult() async {
        let service = FakeCameraCaptureService(authorization: .notDetermined)
        service.authorizationSuspended = true
        let (model, _) = make(service)
        model.enter(active: true)
        for _ in 0..<20 where service.calls.isEmpty { await Task.yield() }
        XCTAssertEqual(model.readiness, .permissionPending)
        XCTAssertEqual(service.calls, ["authorize"])
        service.completeAuthorization(.authorized)
        await model.waitForLifecycle()
        XCTAssertEqual(service.calls, ["authorize", "prepare", "audioOn", "start"])
        XCTAssertEqual(model.readiness, .ready)
        model.leave(); await model.waitForLifecycle()
    }
    func testLeavingDuringPermissionDoesNotStartCamera() async {
        let service = FakeCameraCaptureService(authorization: .notDetermined)
        service.authorizationSuspended = true
        let (model, _) = make(service)
        model.enter(active: true)
        for _ in 0..<20 where service.calls.isEmpty { await Task.yield() }
        model.leave()
        service.completeAuthorization(.authorized)
        await model.waitForLifecycle()
        XCTAssertFalse(service.calls.contains("prepare"))
        XCTAssertFalse(service.calls.contains("start"))
        XCTAssertEqual(model.readiness, .inactive)
    }
    func testSessionStartsOnlyWhenActive() async {
        let service = FakeCameraCaptureService(authorization: .authorized)
        let (model, _) = make(service)
        model.enter(active: false)
        await model.waitForLifecycle()
        XCTAssertEqual(service.calls, ["stop"])
        XCTAssertEqual(model.readiness, .inactive)
        model.setActive(true)
        await model.waitForLifecycle()
        XCTAssertEqual(service.calls, ["stop", "authorize", "prepare", "audioOn", "start"])
        XCTAssertEqual(model.readiness, .ready)
        model.setActive(false)
        await model.waitForLifecycle()
        XCTAssertEqual(service.calls.last, "stop")
        model.leave()
        await model.waitForLifecycle()
    }
    func testDeniedPermissionResult() async {
        let service = FakeCameraCaptureService(authorization: .notDetermined)
        service.grantOnRequest = false
        let (model, _) = make(service)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .denied)
        XCTAssertEqual(service.calls, ["authorize", "stop"])
        model.leave(); await model.waitForLifecycle()
    }
    func testFailureCannotBeOverwrittenByOrientation() async {
        let service = FakeCameraCaptureService()
        service.preparationFailure = .configurationFailed
        let (model, source) = make(service)
        model.enter(active: true); await model.waitForLifecycle()
        source.send(.landscapeLeft); source.send(.portrait)
        XCTAssertEqual(model.readiness, .failed(.configurationFailed))
        XCTAssertFalse(service.calls.contains("start"))
        service.preparationFailure = nil
        model.retry(); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .ready)
        service.fail(.runtimeFailure)
        source.send(.portrait)
        XCTAssertEqual(model.readiness, .failed(.runtimeFailure))
        model.leave(); await model.waitForLifecycle()
    }
    func testWideCameraRequirementAndDiscoveredFlipCapability() async {
        let service = FakeCameraCaptureService()
        service.rearWideAvailable = false
        let (model, _) = make(service)
        XCTAssertFalse(model.canFlip)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .unavailable)
        XCTAssertNil(model.sessionState.deviceKind)
        service.rearWideAvailable = true
        service.frontAvailable = false
        model.retry(); await model.waitForLifecycle()
        XCTAssertEqual(model.sessionState.deviceKind, .wideAngle)
        XCTAssertFalse(model.canFlip)
        await model.flip()
        XCTAssertFalse(service.calls.contains("switch"))
        model.leave(); await model.waitForLifecycle()
    }
    func testDefinitePosturesDecideReadinessAndProjectStaysImmutable() async {
        for project in ProjectOrientation.allCases {
            let (model, source) = make(project: project)
            model.enter(active: true); await model.waitForLifecycle()
            for posture in CameraDeviceOrientation.allCases where posture.isDefinite {
                source.send(posture)
                let eligible = project == .portrait9x16 ? posture == .portrait : [.landscapeLeft, .landscapeRight].contains(posture)
                XCTAssertEqual(model.readiness, eligible ? .ready : .mismatch, "\(project) \(posture)")
                XCTAssertEqual(model.capturePosture, posture)
                XCTAssertEqual(model.projectOrientation, project)
            }
            model.leave(); await model.waitForLifecycle()
        }
    }
    func testInitialUnknownPostureIsProvisionalPortraitNotAMismatch() async {
        // UIDevice reports .unknown until the first physical rotation; launching upright must not
        // demand a rotation before Portrait is recognised.
        let (portrait, _) = make(project: .portrait9x16, posture: .unknown)
        portrait.enter(active: true); await portrait.waitForLifecycle()
        XCTAssertNil(portrait.stablePosture)
        XCTAssertEqual(portrait.capturePosture, .portrait)
        XCTAssertEqual(portrait.readiness, .ready)
        portrait.leave(); await portrait.waitForLifecycle()

        // A landscape project under the same provisional posture is a genuine mismatch.
        let (landscape, _) = make(project: .landscape16x9, posture: .unknown)
        landscape.enter(active: true); await landscape.waitForLifecycle()
        XCTAssertEqual(landscape.readiness, .mismatch)
        landscape.leave(); await landscape.waitForLifecycle()
    }
    func testProvisionalPostureFollowsInterfaceOrientationUntilDeviceReports() async {
        let (model, source) = make(project: .portrait9x16, posture: .unknown)
        model.enter(active: true); await model.waitForLifecycle()
        model.updateInterface(.landscapeLeft)
        XCTAssertEqual(model.capturePosture, .landscapeRight, "interface and device landscape sides are inverted")
        XCTAssertEqual(model.readiness, .mismatch)
        model.updateInterface(.portrait)
        XCTAssertEqual(model.readiness, .ready)
        // Once the device reports a definite posture, the interface no longer stands in.
        source.send(.landscapeLeft)
        model.updateInterface(.portrait)
        XCTAssertEqual(model.readiness, .mismatch)
        model.leave(); await model.waitForLifecycle()
    }
    func testIndefinitePosturesPreserveLastStablePostureAndNeverPresentRotateOnTheirOwn() async {
        let (model, source) = make(project: .portrait9x16, posture: .portrait)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .ready)
        for posture in [CameraDeviceOrientation.unstable, .faceUp, .faceDown, .unknown] {
            source.send(posture)
            XCTAssertEqual(model.deviceOrientation, posture)
            XCTAssertEqual(model.stablePosture, .portrait)
            XCTAssertEqual(model.readiness, .ready, "\(posture) must not present Rotate your iPhone after upright Portrait")
        }
        source.send(.landscapeLeft)
        XCTAssertEqual(model.readiness, .mismatch)
        source.send(.faceUp)
        XCTAssertEqual(model.stablePosture, .landscapeLeft, "face up preserves the last definite posture")
        XCTAssertEqual(model.readiness, .mismatch)
        source.send(.portrait)
        XCTAssertEqual(model.readiness, .ready, "returning upright recovers readiness")
        model.leave(); await model.waitForLifecycle()
    }
    func testInterfaceAndPresentationAreIndependentOfPhysicalEligibility() async {
        let (model, source) = make(project: .landscape16x9, posture: .landscapeLeft)
        model.enter(active: true); await model.waitForLifecycle()
        model.updateInterface(.portrait)
        XCTAssertEqual(model.presentation.angle, 90)
        XCTAssertEqual(model.readiness, .ready)
        model.updateInterface(.landscapeRight)
        XCTAssertEqual(model.presentation.angle, 0)
        model.updateInterface(.landscapeLeft)
        XCTAssertEqual(model.presentation.angle, 180)
        model.updateInterface(.unknown)
        XCTAssertEqual(model.presentation.angle, 180)
        source.send(.faceDown)
        // Face down keeps the last definite landscape posture; presentation is untouched either way.
        XCTAssertEqual(model.readiness, .ready)
        XCTAssertEqual(model.presentation.angle, 180)
        source.send(.portrait)
        XCTAssertEqual(model.readiness, .mismatch)
        XCTAssertEqual(model.presentation.angle, 180)
        model.leave(); await model.waitForLifecycle()
    }
    func testBackgroundForegroundLeavingAndReentry() async {
        let service = FakeCameraCaptureService()
        let (model, _) = make(service)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertTrue(service.state.isRunning)
        await model.flip()
        await model.zoom(to: 2)
        model.setActive(false); await model.waitForLifecycle()
        XCTAssertFalse(service.state.isRunning)
        XCTAssertEqual(model.readiness, .inactive)
        model.setActive(true); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .ready)
        XCTAssertEqual(model.sessionState.position, .front)
        XCTAssertTrue(model.presentation.mirrored)
        model.leave(); await model.waitForLifecycle()
        model.setActive(true); await model.waitForLifecycle()
        XCTAssertFalse(service.state.isRunning)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertEqual(model.readiness, .ready)
        model.leave(); await model.waitForLifecycle()
    }
    func testInterruptionRecoveryHonorsVisibility() async {
        let service = FakeCameraCaptureService()
        let (model, _) = make(service)
        model.enter(active: true); await model.waitForLifecycle()
        service.interrupt()
        XCTAssertEqual(model.readiness, .interrupted)
        XCTAssertFalse(model.canFlip)
        service.endInterruption()
        XCTAssertEqual(model.readiness, .ready)
        service.interrupt()
        model.leave(); await model.waitForLifecycle()
        service.endInterruption()
        XCTAssertFalse(service.state.isRunning)
        XCTAssertEqual(model.readiness, .inactive)
    }
    func testSwitchMirroringAndZoomClamp() async {
        let service = FakeCameraCaptureService()
        let (model, _) = make(service)
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertTrue(model.canFlip)
        XCTAssertFalse(model.presentation.mirrored)
        await model.zoom(to: 8)
        XCTAssertEqual(model.sessionState.zoom, 2)
        await model.zoom(to: 0.1)
        XCTAssertEqual(model.sessionState.zoom, 1)
        await model.zoom(to: 1.4)
        XCTAssertEqual(model.sessionState.zoom, 1.4)
        await model.flip()
        XCTAssertEqual(model.sessionState.position, .front)
        XCTAssertTrue(model.presentation.mirrored)
        XCTAssertFalse(model.canZoom)
        await model.zoom(to: 2)
        XCTAssertEqual(model.sessionState.zoom, 1)
        await model.flip()
        XCTAssertFalse(model.presentation.mirrored)
        XCTAssertEqual(model.projectOrientation, .portrait9x16)
        XCTAssertEqual(CameraZoomPolicy.clamp(.nan), 1)
        model.leave(); await model.waitForLifecycle()
    }
    // MARK: - Recording-start posture gate is the readiness posture (ADR-033)

    private func ready(_ service: FakeCameraCaptureService, project: ProjectOrientation = .portrait9x16, posture: CameraDeviceOrientation = .portrait,
                       grace: Duration = CameraModel.orientationTransitionGrace) async -> (CameraModel, FakeCameraOrientationSource) {
        let (model, source) = make(service, project: project, posture: posture, grace: grace)
        model.enter(active: true)
        await model.waitForLifecycle()
        return (model, source)
    }

    func testDefinitePortraitShutterStartsRecording() async {
        let service = FakeCameraCaptureService()
        let (model, _) = await ready(service)
        XCTAssertEqual(model.capturePosture, .portrait)
        XCTAssertTrue(model.shutterEnabled)
        await model.shutterTapped()
        XCTAssertEqual(service.calls.last, "startRecording", "an enabled shutter must reach the capture service")
        XCTAssertTrue(model.isRecordingActive)
        model.leave(); await model.waitForLifecycle()
    }

    // MARK: Recording-start orientation (ADR-033 amendment 2026-11-24)

    /// Leaves the Camera screen and comes back with the restarted source still reporting `.unknown`.
    private func roundTrip(_ model: CameraModel, _ source: FakeCameraOrientationSource) async {
        model.leave(); await model.waitForLifecycle()
        source.send(.unknown)              // what the restarted source delivers before any new sample
        model.enter(active: true); await model.waitForLifecycle()
    }

    private func settle(until predicate: () -> Bool, attempts: Int = 300) async {
        for _ in 0..<attempts where !predicate() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    func testFlatLaunchEnablesTheShutterOnlyOnceUprightPortraitIsPhysicallyConfirmed() async {
        for launch in [CameraDeviceOrientation.faceUp, .faceDown, .unknown] {
            let service = FakeCameraCaptureService()
            let (model, source) = await ready(service, posture: launch)
            model.updateInterface(.portrait)
            XCTAssertEqual(model.readiness, .ready, "\(launch): no Rotate guidance for a flat or unknown reading")
            XCTAssertNil(model.recordingStartPosture, "\(launch)")
            XCTAssertFalse(model.shutterEnabled, "\(launch): a Portrait interface alone is not enough")
            await model.shutterTapped()
            XCTAssertFalse(service.calls.contains("startRecording"), "\(launch): a disabled shutter never starts")

            // The phone is then held upright: still settling → still disabled; confirmed → enabled at once.
            source.send(.unstable)
            XCTAssertFalse(model.shutterEnabled, "\(launch): settling")
            source.send(.portrait)
            XCTAssertEqual(model.recordingStartPosture, .portrait)
            XCTAssertTrue(model.shutterEnabled, "\(launch): confirmed upright Portrait")
            await model.shutterTapped()
            XCTAssertEqual(service.calls.last, "startRecording", "\(launch): the enabled tap reaches the recording-start path")
            XCTAssertTrue(model.isRecordingActive)
            model.leave(); await model.waitForLifecycle()
        }
    }

    func testTemporaryUnknownDuringAScreenTransitionKeepsTheConfirmedPortrait() async {
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service)
        XCTAssertNil(model.transitionPosture, "no exception while Portrait is simply being reported")
        await roundTrip(model, source)
        XCTAssertEqual(model.deviceOrientation, .unknown)
        XCTAssertEqual(model.transitionPosture, .portrait, "the transition began with a confirmed Portrait")
        XCTAssertTrue(model.shutterEnabled)
        source.send(.unstable)             // the source settling does not end it
        XCTAssertTrue(model.shutterEnabled)
        let callsBefore = service.calls.count
        await model.shutterTapped()
        XCTAssertEqual(service.calls.dropFirst(callsBefore).first, "startRecording", "the enabled tap reaches the recording-start path")
        XCTAssertTrue(model.isRecordingActive)
        model.leave(); await model.waitForLifecycle()

        // A real Portrait sample ends the exception and takes over as an ordinary confirmed reading.
        let service2 = FakeCameraCaptureService()
        let (model2, source2) = await ready(service2)
        await roundTrip(model2, source2)
        source2.send(.portrait)
        XCTAssertNil(model2.transitionPosture)
        XCTAssertTrue(model2.shutterEnabled)
        model2.leave(); await model2.waitForLifecycle()
    }

    func testTheTransitionExpiresWhileStillUnknownAndRepeatedUnknownDoesNotExtendIt() async {
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service, grace: .milliseconds(150))
        await roundTrip(model, source)
        XCTAssertTrue(model.shutterEnabled)
        // Unknown keeps arriving for well past the deadline.
        let clock = ContinuousClock(), start = clock.now
        while clock.now - start < .milliseconds(600) {
            source.send(.unknown)
            try? await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(model.transitionPosture, "the deadline was fixed when the transition began")
        XCTAssertEqual(model.readiness, .ready, "still no Rotate guidance")
        XCTAssertFalse(model.shutterEnabled, "expired while still Unknown")
        await model.shutterTapped()
        XCTAssertFalse(service.calls.contains("startRecording"))
        source.send(.portrait)
        XCTAssertTrue(model.shutterEnabled, "a confirmed Portrait enables it again")
        model.leave(); await model.waitForLifecycle()
    }

    func testAnExplicitNonPortraitReadingClearsTheExceptionImmediately() async {
        for reading in [CameraDeviceOrientation.faceUp, .faceDown, .landscapeLeft, .portraitUpsideDown] {
            // During a transition.
            let service = FakeCameraCaptureService()
            let (model, source) = await ready(service)
            await roundTrip(model, source)
            XCTAssertTrue(model.shutterEnabled, "\(reading)")
            source.send(reading)
            XCTAssertNil(model.transitionPosture, "\(reading) clears the exception")
            XCTAssertFalse(model.shutterEnabled, "\(reading)")
            source.send(.unknown)
            XCTAssertFalse(model.shutterEnabled, "\(reading): Unknown afterwards does not bring it back")
            await model.shutterTapped()
            XCTAssertFalse(service.calls.contains("startRecording"), "\(reading)")
            // …and the next transition has no Portrait to stand on.
            await roundTrip(model, source)
            XCTAssertNil(model.transitionPosture, "\(reading) was the last explicit reading")
            XCTAssertFalse(model.shutterEnabled, "\(reading)")
            model.leave(); await model.waitForLifecycle()
        }
        // Outside any transition: after a confirmed Portrait, face up / face down / Unknown / Unstable disable it.
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service)
        for reading in [CameraDeviceOrientation.faceUp, .faceDown, .unknown, .unstable] {
            source.send(.portrait)
            XCTAssertTrue(model.shutterEnabled)
            source.send(reading)
            XCTAssertFalse(model.shutterEnabled, "\(reading) outside a transition")
            if !reading.isDefinite { XCTAssertEqual(model.readiness, .ready, "\(reading): no Rotate guidance") }
            await model.shutterTapped()
            XCTAssertFalse(service.calls.contains("startRecording"), "\(reading)")
        }
        model.leave(); await model.waitForLifecycle()
    }

    func testAnActiveRecordingIsNotAffectedByTheStartRule() async {
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service)
        await model.shutterTapped()
        await settle { model.recording.phase == .recording }
        XCTAssertTrue(model.isRecordingActive)
        source.send(.faceUp)               // the phone is laid flat mid-recording
        XCTAssertTrue(model.isRecordingActive, "the rule applies only to starting a new recording")
        XCTAssertEqual(model.readiness, .recording)
        XCTAssertTrue(model.shutterEnabled, "the shutter can still stop the recording")
        model.leave(); await model.waitForLifecycle()
    }

    func testUnknownWithoutPortraitFallbackNeverStarts() async {
        // C: no stable posture and a Landscape interface → provisional Landscape → not ready, not started.
        let service = FakeCameraCaptureService()
        let (model, _) = await ready(service, posture: .unknown)
        model.updateInterface(.landscapeLeft)
        XCTAssertNil(model.stablePosture)
        XCTAssertEqual(model.capturePosture, .landscapeRight)
        XCTAssertEqual(model.readiness, .mismatch)
        XCTAssertFalse(model.shutterEnabled)
        await model.shutterTapped()
        XCTAssertFalse(service.calls.contains("startRecording"))
        XCTAssertFalse(model.isRecordingActive)
        model.leave(); await model.waitForLifecycle()
    }

    func testLandscapePostureIsRefusedByReadinessAndRecordingAlike() async {
        // D: a definite Landscape reading is a mismatch; even a forced tap never reaches the service.
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service)
        source.send(.landscapeLeft)
        XCTAssertEqual(model.readiness, .mismatch)
        XCTAssertFalse(model.shutterEnabled)
        await model.shutterTapped()
        XCTAssertFalse(service.calls.contains("startRecording"))
        model.leave(); await model.waitForLifecycle()
    }

    func testNavigationRoundTripWithStillPhoneRecordsWithoutWiggle() async {
        // E: enter → Portrait ready → leave (orientation stops) → re-enter where UIKit reports
        // `.unknown` until the next motion sample → shutter starts recording immediately.
        let service = FakeCameraCaptureService()
        let (model, source) = await ready(service)
        XCTAssertEqual(model.readiness, .ready)
        model.leave(); await model.waitForLifecycle()
        XCTAssertFalse(service.state.isRunning)
        source.send(.unknown) // what the restarted source delivers before any new sample
        model.enter(active: true); await model.waitForLifecycle()
        XCTAssertTrue(service.state.isRunning)
        XCTAssertEqual(model.deviceOrientation, .unknown)
        XCTAssertEqual(model.capturePosture, .portrait)
        XCTAssertEqual(model.readiness, .ready)
        XCTAssertTrue(model.shutterEnabled)
        let callsBefore = service.calls.count
        await model.shutterTapped()
        XCTAssertEqual(service.calls.dropFirst(callsBefore).first, "startRecording", "no physical movement required after a round trip")
        XCTAssertTrue(model.isRecordingActive)
        model.leave(); await model.waitForLifecycle()
    }

    func testDurationPickerStepsOneSecondAndClampsToRange() {
        XCTAssertEqual(CameraDuration.three.advanced(by: 1), .four)
        XCTAssertEqual(CameraDuration.three.advanced(by: -1), .two)
        XCTAssertEqual(CameraDuration.five.advanced(by: 1), .five, "upper clamp")
        XCTAssertEqual(CameraDuration.one.advanced(by: -1), .one, "lower clamp")
        XCTAssertEqual(CameraDuration.one.advanced(by: 9), .five)
        XCTAssertEqual(CameraDuration.five.advanced(by: -9), .one)
        XCTAssertEqual(CameraDuration.four.advanced(by: 0), .four)
    }
    func testDurationPickerWindowKeepsSelectionCentred() {
        XCTAssertEqual(CameraDuration.three.visibleWindow, [.two, .three, .four], "default 2s [3s] 4s")
        XCTAssertEqual(CameraDuration.two.visibleWindow, [.one, .two, .three])
        XCTAssertEqual(CameraDuration.four.visibleWindow, [.three, .four, .five])
        XCTAssertEqual(CameraDuration.one.visibleWindow, [nil, .one, .two], "1s sits centred with no left neighbour")
        XCTAssertEqual(CameraDuration.five.visibleWindow, [.four, .five, nil])
        for duration in CameraDuration.allCases { XCTAssertEqual(duration.visibleWindow[1], duration) }
        XCTAssertEqual(CameraDuration.one.accessibilityValueText, "1 second")
        XCTAssertEqual(CameraDuration.three.accessibilityValueText, "3 seconds")
    }
    // MARK: Remembered duration (ADR-029 clarification 2026-11-24)

    private func makeModel(preference: any CameraDurationPreferenceStoring) -> CameraModel {
        let camera = FakeCameraCaptureService()
        let recording = RecordingCoordinator(
            service: camera,
            staging: RecordingStagingStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("CameraModelTests-\(UUID().uuidString)")),
            photos: FakePhotosLibrarySaver(), inspector: FakeRecordingMediaInspector(), thumbnails: FakeRecordingThumbnailGenerator(),
            haptics: FakeCompletionHaptic(), backgroundTasks: ImmediateBackgroundTaskRunner())
        return CameraModel(projectOrientation: .portrait9x16, service: camera, orientation: FakeCameraOrientationSource(.portrait),
                           recording: recording, microphone: FakeMicrophoneAuthorization(), durationPreference: preference)
    }

    func testSelectedDurationIsRememberedAcrossLaunchesAndInvalidValuesFallBackToThree() throws {
        let suiteName = "CameraModelTests-duration-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let key = UserDefaultsCameraDurationPreference.key

        // First launch: nothing saved → 3 s, and nothing is written until the user chooses.
        let first = makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults))
        XCTAssertEqual(first.selectedDuration, .three)
        XCTAssertNil(defaults.object(forKey: key))

        // The user picks 5 s: the number of seconds is stored (not a label).
        first.selectedDuration = .five
        XCTAssertEqual(defaults.object(forKey: key) as? Int, 5)

        // A fresh launch (a new model over the same preference store) restores it.
        let relaunched = makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults))
        XCTAssertEqual(relaunched.selectedDuration, .five)
        relaunched.selectedDuration = .one
        XCTAssertEqual(makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults)).selectedDuration, .one)

        // Invalid stored values fall back to 3 s; the next valid choice replaces them.
        for invalid in [0, 6, -1, 42] as [Any] + ["five", "3s", 2.5] as [Any] {
            defaults.set(invalid, forKey: key)
            let model = makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults))
            XCTAssertEqual(model.selectedDuration, .three, "\(invalid)")
        }
        defaults.set(9, forKey: key)
        let recovered = makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults))
        XCTAssertEqual(recovered.selectedDuration, .three)
        recovered.selectedDuration = .two
        XCTAssertEqual(defaults.object(forKey: key) as? Int, 2)

        // Every supported preset round-trips.
        for preset in CameraDuration.allCases {
            defaults.set(preset.rawValue, forKey: key)
            XCTAssertEqual(makeModel(preference: UserDefaultsCameraDurationPreference(defaults: defaults)).selectedDuration, preset)
        }
    }

    func testDurationSelectionIsFeatureStateOnly() {
        let service = FakeCameraCaptureService()
        let (model, _) = make(service)
        XCTAssertEqual(model.selectedDuration, .three)
        for duration in CameraDuration.allCases { model.selectedDuration = duration; XCTAssertEqual(model.selectedDuration, duration) }
        // VoiceOver adjustment and drag snapping route through the same clamped stepping.
        model.selectedDuration = model.selectedDuration.advanced(by: 1)
        model.selectedDuration = model.selectedDuration.advanced(by: -9)
        XCTAssertEqual(model.selectedDuration, .one)
        XCTAssertTrue(service.calls.isEmpty, "duration changes must never reach the camera service")
    }
}
