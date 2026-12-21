import AVFoundation
import Foundation

/// Every way an Export can end without a result, typed (AGENTS Error Rule). User copy is chosen from these; framework
/// error strings never reach the user.
enum ExportFailure: Error, Equatable, Sendable {
    /// ADR-026 / Task 21: nothing is started.
    case blocked(ExportBlockReason)
    /// The storage precheck failed (Task 25): nothing is started.
    case insufficientStorage(requiredBytes: Int64, usableBytes: Int64)
    /// Capacity unreadable or the estimate invalid (fail-closed): nothing is started.
    case storageUnknown
    /// Strict composition inputs (ADR-060): required media missing or unreadable — never silently left out.
    case clipMediaMissing(clipID: UUID)
    case clipMediaUnreadable(clipID: UUID)
    case clipAudioUnavailable(clipID: UUID)
    case clipVideoIncomplete(clipID: UUID)
    case musicUnavailable
    /// Ran out of space while writing (Task 27).
    case storageFull
    /// Any other render, write or validation failure.
    case renderFailed
    /// The user cancelled, or the app went to the background (ADR-060: no background export).
    case cancelled

    init(_ error: Error) {
        switch error {
        case let failure as ExportFailure: self = failure
        case is CancellationError: self = .cancelled
        case let composition as PreviewCompositionError:
            switch composition {
            case .mediaMissing(let id): self = .clipMediaMissing(clipID: id)
            case .mediaUnreadable(let id): self = .clipMediaUnreadable(clipID: id)
            case .clipAudioUnavailable(let id): self = .clipAudioUnavailable(clipID: id)
            case .clipVideoIncomplete(let id): self = .clipVideoIncomplete(clipID: id)
            case .musicUnavailable: self = .musicUnavailable
            case .emptyRequest: self = .blocked(.empty)
            case .assemblyFailed: self = .renderFailed
            }
        case let render as ExportRenderError:
            self = render == .storageFull ? .storageFull : .renderFailed
        default:
            self = .renderFailed
        }
    }
}

/// Renders a snapshot into a committed export result (the coordinator's only render dependency, faked in tests).
protocol ExportRendering: Sendable {
    /// `progress` is the real processed fraction (0…1), called off the Main Actor. Throws `ExportFailure`. A thrown
    /// failure leaves nothing on disk.
    func render(_ snapshot: ExportSnapshot, progress: @escaping @Sendable (Double) -> Void) async throws -> ExportArtifact
}

/// Production export: storage precheck → operation directory → strict shared composition → Reader / Writer render →
/// output validation → manifest. Any failure or cancellation removes the whole operation directory. The snapshot's
/// committed media is registered as in use for the whole render, so deferred cleanup never removes it underneath.
struct ExportRenderService: ExportRendering {
    let store: ExportArtifactStore
    /// The shared builder; strict mode is always switched on here.
    let builder: VideoCompositionBuilder
    var usage: PreviewMediaUsageRegistry?
    /// Usable capacity of the volume that receives the output; nil = unknown (fails closed).
    let capacity: @Sendable () async -> Int64?

    func render(_ snapshot: ExportSnapshot, progress: @escaping @Sendable (Double) -> Void) async throws -> ExportArtifact {
        let estimatedBytes = try? ExportStorageEstimator.estimatedOutputBytes(durationSeconds: snapshot.durationSeconds)
        switch ExportStorageEstimator.check(durationSeconds: snapshot.durationSeconds, usableCapacityBytes: await capacity()) {
        case .sufficient: break
        case .insufficient(let required, let usable): throw ExportFailure.insufficientStorage(requiredBytes: required, usableBytes: usable)
        case .capacityUnknown, .invalidEstimate: throw ExportFailure.storageUnknown
        }
        try Task.checkCancellation()
        let token = UUID()
        await usage?.register(snapshot.request.mediaPaths, token: token)
        let operation: ExportOperation
        do {
            operation = try await store.beginOperation()
        } catch {
            await usage?.release(token)
            throw ExportFailure.renderFailed
        }
        do {
            var strict = builder
            strict.isStrict = true
            let built = try await strict.build(snapshot.request)
            try Task.checkCancellation()
            let run = ExportRenderRun(built: built, audioMix: built.audioMix(levels: snapshot.levels),
                                      overlays: ExportCaptionOverlay.make(for: snapshot.captions),
                                      outputURL: operation.outputURL, progress: progress)
            try await run.run()
            try await ExportOutputValidator.validate(operation.outputURL, expectedDuration: built.timeline.duration)
            try Task.checkCancellation()
            let artifact = try await store.commit(operation, projectID: snapshot.projectID, fingerprint: snapshot.fingerprint,
                                                  durationSeconds: built.timeline.duration.seconds,
                                                  estimatedByteCount: estimatedBytes)
            await usage?.release(token)
            #if DEBUG
            // Owner-approved 2026-12-21: estimate vs. actual output size for device runs (also in the manifest).
            let estimate = estimatedBytes ?? 0
            let ratio = estimate > 0 ? Double(artifact.manifest.byteCount) / Double(estimate) : 0
            MellowLog.app.info("Export size estimated=\(estimate, privacy: .public) actual=\(artifact.manifest.byteCount, privacy: .public) ratio=\(String(format: "%.3f", ratio), privacy: .public) duration=\(String(format: "%.3f", snapshot.durationSeconds), privacy: .public)")
            #endif
            return artifact
        } catch {
            await store.discard(operationID: operation.id)
            await usage?.release(token)
            let failure = ExportFailure(error)
            if failure != .cancelled {
                MellowLog.app.error("Export failed \(String(describing: failure), privacy: .public)")
            }
            throw failure
        }
    }
}
