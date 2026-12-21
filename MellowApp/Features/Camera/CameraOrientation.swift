import CoreMotion
import UIKit

enum CameraDeviceOrientation: String, Sendable, CaseIterable {
    case portrait, portraitUpsideDown, landscapeLeft, landscapeRight, faceUp, faceDown, unknown, unstable
    init(_ value: UIDeviceOrientation) {
        switch value {
        case .portrait: self = .portrait
        case .portraitUpsideDown: self = .portraitUpsideDown
        case .landscapeLeft: self = .landscapeLeft
        case .landscapeRight: self = .landscapeRight
        case .faceUp: self = .faceUp
        case .faceDown: self = .faceDown
        default: self = .unknown
        }
    }
    func matches(_ project: ProjectOrientation) -> Bool {
        switch (project, self) {
        case (.portrait9x16, .portrait), (.landscape16x9, .landscapeLeft), (.landscape16x9, .landscapeRight): return true
        default: return false
        }
    }
    /// A posture the device can actually be held in; face up/down, unknown and unstable are not
    /// capture postures and must never be presented as a landscape mismatch on their own.
    var isDefinite: Bool {
        switch self {
        case .portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight: return true
        case .faceUp, .faceDown, .unknown, .unstable: return false
        }
    }
}

enum CameraInterfaceOrientation: Sendable {
    case portrait, portraitUpsideDown, landscapeLeft, landscapeRight, unknown
    init(_ orientation: UIInterfaceOrientation) {
        switch orientation {
        case .portrait: self = .portrait
        case .portraitUpsideDown: self = .portraitUpsideDown
        case .landscapeLeft: self = .landscapeLeft
        case .landscapeRight: self = .landscapeRight
        default: self = .unknown
        }
    }
    var previewAngle: CGFloat? {
        switch self {
        case .portrait: return 90
        case .portraitUpsideDown: return 270
        case .landscapeLeft: return 180
        case .landscapeRight: return 0
        case .unknown: return nil
        }
    }
    /// Provisional physical posture before any stable device reading exists (UIDevice reports
    /// `.unknown` until the first rotation). Interface and device landscape sides are inverted.
    var provisionalPosture: CameraDeviceOrientation {
        switch self {
        case .portrait, .unknown: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        }
    }
}

struct CameraPreviewPresentation: Equatable {
    var angle: CGFloat = 90
    var mirrored = false
}

@MainActor
protocol CameraOrientationSource: AnyObject {
    var current: CameraDeviceOrientation { get }
    func start(_ update: @escaping @MainActor (CameraDeviceOrientation) -> Void)
    func stop()
}

/// UIKit classifies physical posture. Every change immediately makes capture ineligible;
/// 150ms of unchanged posture settles the signal, without changing project/interface state.
@MainActor
final class DeviceCameraOrientationSource: CameraOrientationSource {
    private(set) var current: CameraDeviceOrientation = .unknown
    private var observation: Task<Void, Never>?
    private var settle: Task<Void, Never>?
    func start(_ update: @escaping @MainActor (CameraDeviceOrientation) -> Void) {
        guard observation == nil else { return }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        receive(update)
        observation = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UIDevice.orientationDidChangeNotification) {
                guard !Task.isCancelled else { return }
                self?.receive(update)
            }
        }
    }
    private func receive(_ update: @escaping @MainActor (CameraDeviceOrientation) -> Void) {
        settle?.cancel()
        current = .unstable
        update(.unstable)
        settle = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            guard let self else { return }
            current = CameraDeviceOrientation(UIDevice.current.orientation)
            update(current)
        }
    }
    func stop() {
        observation?.cancel(); observation = nil
        settle?.cancel(); settle = nil
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
    }
    deinit { observation?.cancel(); settle?.cancel() }
}

// MARK: - Gravity posture (ADR-033 Revision 1, 2026-12-20)

/// Core Motion gravity in the device frame (x toward the right edge, y toward the top edge, z out of the screen), in g.
struct GravityVector: Equatable, Sendable {
    var x: Double
    var y: Double
    var z: Double
}

/// Classifies physical posture from gravity so a phone held still in a stand is classified from its first sample.
/// Tilt θ is the angle between the screen plane and vertical; φ is the in-plane direction (0° upright Portrait).
///
/// ADR-033 Amendment 3 (2026-12-21): forward / backward tilt is not a capture limit. The tilt thresholds are
/// orientation-confidence boundaries — whether the in-plane gravity component (≈ cos θ g) is large enough to trust φ.
/// Near horizontal (entered at θ > 80°, left at θ ≤ 75°) φ is ignored: a definite posture confirmed earlier in this
/// visit is kept unchanged (so no Unstable is reported), and only without one is the sample Face Up / Face Down.
/// Limitation: an in-plane rotation made while near horizontal is not detected.
enum GravityPostureClassifier {
    /// φ is trusted at θ ≤ 75°; a near-horizontal Face Up / Face Down reading leaves the near-horizontal state only here.
    static let confidentDirectionTilt = 75.0
    /// A sample becomes near horizontal only at θ > 80° unless the current reading is already Face Up / Face Down.
    static let nearFlatEntryTilt = 80.0
    /// A confirmed in-plane direction is kept while φ stays within 50° of its center (entry boundary 45°).
    static let directionKeepHalfWidth = 50.0
    static let validMagnitude = 0.5...1.5

    private static let centers: [(CameraDeviceOrientation, Double)] = [
        (.portrait, 0), (.landscapeRight, 90), (.portraitUpsideDown, 180), (.landscapeLeft, -90)
    ]

    /// The posture for `gravity`, given the currently confirmed posture for hysteresis; nil for an invalid sample.
    static func classify(_ gravity: GravityVector, current: CameraDeviceOrientation?) -> CameraDeviceOrientation? {
        guard gravity.x.isFinite, gravity.y.isFinite, gravity.z.isFinite else { return nil }
        let magnitude = (gravity.x * gravity.x + gravity.y * gravity.y + gravity.z * gravity.z).squareRoot()
        guard validMagnitude.contains(magnitude) else { return nil }
        let tilt = asin(min(1, abs(gravity.z) / magnitude)) * 180 / .pi
        let isNearFlat = current == .faceUp || current == .faceDown
        if isNearFlat ? tilt > confidentDirectionTilt : tilt > nearFlatEntryTilt {
            // φ is not trustworthy here: keep a definite posture confirmed in this visit, else report the flat side.
            if let current, current.isDefinite { return current }
            return gravity.z < 0 ? .faceUp : .faceDown
        }
        let direction = atan2(gravity.x, -gravity.y) * 180 / .pi
        if let current, let center = centers.first(where: { $0.0 == current })?.1,
           angularDistance(direction, center) <= directionKeepHalfWidth {
            return current
        }
        return centers.min { angularDistance(direction, $0.1) < angularDistance(direction, $1.1) }?.0
    }

    static func angularDistance(_ a: Double, _ b: Double) -> Double {
        let d = abs((a - b).truncatingRemainder(dividingBy: 360))
        return min(d, 360 - d)
    }
}

@MainActor
protocol GravitySampleProvider: AnyObject {
    var isAvailable: Bool { get }
    /// Delivers samples on the main actor; nil reports a failed sample.
    func start(_ handler: @escaping @MainActor (GravityVector?) -> Void)
    func stop()
}

@MainActor
final class CoreMotionGravityProvider: GravitySampleProvider {
    private let manager = CMMotionManager()
    var isAvailable: Bool { manager.isDeviceMotionAvailable }
    func start(_ handler: @escaping @MainActor (GravityVector?) -> Void) {
        manager.deviceMotionUpdateInterval = 1.0 / 20
        manager.startDeviceMotionUpdates(to: .main) { motion, error in
            let sample = error == nil ? motion.map { GravityVector(x: $0.gravity.x, y: $0.gravity.y, z: $0.gravity.z) } : nil
            MainActor.assumeIsolated { handler(sample) }
        }
    }
    func stop() { manager.stopDeviceMotionUpdates() }
}

/// Reports posture from gravity while the Camera screen is visible and active (CameraModel starts and stops it).
/// A changed classification reports `.unstable` at once and is confirmed after the unchanged settle interval.
/// Falls back to `fallback` (the UIKit rule) for the rest of the visit when device motion is unavailable, no valid
/// sample arrives within `startupTimeout`, or valid samples stop for `dropoutTimeout`.
@MainActor
final class GravityCameraOrientationSource: CameraOrientationSource {
    nonisolated static let settleInterval: Duration = .milliseconds(150)
    nonisolated static let startupTimeout: Duration = .milliseconds(500)
    nonisolated static let dropoutTimeout: Duration = .seconds(1)

    private let provider: any GravitySampleProvider
    private let fallback: any CameraOrientationSource
    private let settleInterval: Duration
    private let startupTimeout: Duration
    private let dropoutTimeout: Duration
    private let clock = ContinuousClock()
    private var update: (@MainActor (CameraDeviceOrientation) -> Void)?
    private var reported: CameraDeviceOrientation = .unknown
    private var confirmed: CameraDeviceOrientation?
    private var pending: CameraDeviceOrientation?
    private var lastValidSample: ContinuousClock.Instant?
    private var settle: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private(set) var isRunning = false
    private(set) var isUsingFallback = false

    /// `nil` provider / fallback mean Core Motion and the UIKit device orientation.
    init(provider: (any GravitySampleProvider)? = nil,
         fallback: (any CameraOrientationSource)? = nil,
         settleInterval: Duration = GravityCameraOrientationSource.settleInterval,
         startupTimeout: Duration = GravityCameraOrientationSource.startupTimeout,
         dropoutTimeout: Duration = GravityCameraOrientationSource.dropoutTimeout) {
        self.provider = provider ?? CoreMotionGravityProvider()
        self.fallback = fallback ?? DeviceCameraOrientationSource()
        self.settleInterval = settleInterval
        self.startupTimeout = startupTimeout
        self.dropoutTimeout = dropoutTimeout
    }

    var current: CameraDeviceOrientation { isUsingFallback ? fallback.current : reported }

    func start(_ update: @escaping @MainActor (CameraDeviceOrientation) -> Void) {
        guard !isRunning else { return }
        isRunning = true
        self.update = update
        reported = .unknown; confirmed = nil; pending = nil; lastValidSample = nil
        guard provider.isAvailable else { useFallback(); return }
        provider.start { [weak self] sample in self?.receive(sample) }
        let startedAt = clock.now
        let startup = startupTimeout, dropout = dropoutTimeout
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard let self, self.isRunning, !self.isUsingFallback else { return }
                let now = self.clock.now
                if let last = self.lastValidSample {
                    if now - last > dropout { self.useFallback(); return }
                } else if now - startedAt > startup {
                    self.useFallback(); return
                }
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        settle?.cancel(); settle = nil
        watchdog?.cancel(); watchdog = nil
        if isUsingFallback { fallback.stop() } else { provider.stop() }
        isUsingFallback = false
        update = nil
        reported = .unknown; confirmed = nil; pending = nil; lastValidSample = nil
    }

    private func receive(_ sample: GravityVector?) {
        guard isRunning, !isUsingFallback, let sample,
              let posture = GravityPostureClassifier.classify(sample, current: confirmed) else { return }
        lastValidSample = clock.now
        if posture == confirmed {
            guard pending != nil else { return }
            settle?.cancel(); settle = nil; pending = nil
            report(posture)
            return
        }
        guard posture != pending else { return }
        pending = posture
        report(.unstable)
        settle?.cancel()
        let interval = settleInterval
        settle = Task { [weak self] in
            do { try await Task.sleep(for: interval) } catch { return }
            guard let self, self.isRunning, !self.isUsingFallback, self.pending == posture else { return }
            self.confirmed = posture
            self.pending = nil
            self.report(posture)
        }
    }

    private func report(_ posture: CameraDeviceOrientation) {
        guard posture != reported else { return }
        reported = posture
        update?(posture)
    }

    private func useFallback() {
        guard isRunning, !isUsingFallback, let update else { return }
        settle?.cancel(); settle = nil
        watchdog?.cancel(); watchdog = nil
        provider.stop()
        isUsingFallback = true
        MellowLog.app.info("Camera posture: gravity unavailable, using the UIKit device orientation")
        fallback.start(update)
    }
}

#if DEBUG
@MainActor
final class FakeCameraOrientationSource: CameraOrientationSource {
    var current: CameraDeviceOrientation
    private var update: (@MainActor (CameraDeviceOrientation) -> Void)?
    init(_ orientation: CameraDeviceOrientation = .portrait) { current = orientation }
    func start(_ update: @escaping @MainActor (CameraDeviceOrientation) -> Void) { self.update = update; update(current) }
    func stop() { update = nil }
    func send(_ value: CameraDeviceOrientation) { current = value; update?(value) }
}
#endif
