import Foundation
import OSLog

enum MellowLog {
    static let app = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.example.Mellow",
        category: "app"
    )
    /// Structured, low-volume recording pipeline events (finalize/validate/save). Never logs media
    /// contents; no per-frame/progress spam.
    static let recording = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.example.Mellow",
        category: "recording"
    )
}

#if DEBUG
/// Opt-in DEBUG trace of the import storage decisions (ADR-050 050-C C0 / C0a / C1 / C2 / C3 / CR) for the Phase 6
/// iPhone 12 measurement runs. Off unless the app is launched with `-debugImportStorageLog`; never compiled into
/// Release. Each line restates one decision that already ran — the exact requirement, usable capacity and verdict
/// it used — and never reads capacity or runs the estimator itself. Fields are numbers and fixed tokens only:
/// no paths, file names or Photos identifiers. `work` is the estimated additional bytes (source copy for C0 / C0a,
/// normalized output + metadata for C1 – CR) and `reserve` is the 256 MiB Import policy reserve, kept apart;
/// `required = work + reserve`. A value the decision did not have is `unknown`, never 0.
enum ImportStorageDecisionLog {
    static let launchArgument = "-debugImportStorageLog"
    static let isEnabled = isEnabled(arguments: ProcessInfo.processInfo.arguments)

    static func isEnabled(arguments: [String]) -> Bool { arguments.contains(launchArgument) }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.example.Mellow", category: "importStorage")

    /// Notice level so the line persists in the device log store (`log collect`) without a live console.
    static func record(_ fields: @autoclosure () -> String) {
        guard isEnabled else { return }
        let line = fields()
        logger.notice("import-storage \(line, privacy: .public)")
    }

    /// Where the decision's usable capacity came from.
    enum CapacitySource: String {
        /// Read from the volume by the decision itself.
        case read
        /// The DEBUG device-control override replaced the reading.
        case simulated
        /// The reading was nil, negative or failed (fail closed).
        case unreadable
        /// The decision ended before capacity was consulted.
        case notRead
        /// Capacity was read but the decision did not use it (invalid estimate).
        case unused
    }

    // MARK: C0 / C0a

    /// One copy-admission decision. `check` is the typed result before `ImportCopyAdmission.verdict` reduces it; nil
    /// when the decision refused before any check ran (`refusal` then says why).
    static func copyFields(_ boundary: ImportCopyBoundary, sourceBytes: Int64?, check: ImportStorageCheck?,
                           refusal: ImportCopyRefusalReason? = nil) -> String {
        let name = boundary == .c0TransferCopy ? "C0" : "C0a"
        guard let check else {
            return fields(name, verdict: "refused", work: sourceBytes, reserve: nil, required: nil, usable: nil,
                          capacity: .notRead, extra: ["reason=\(token(refusal ?? .invalidEstimate))"])
        }
        switch check {
        case .sufficient(let required, let usable):
            return fields(name, verdict: "sufficient", work: sourceBytes, reserve: reserve(required, sourceBytes),
                          required: required, usable: usable, capacity: .read)
        case .insufficient(let required, let usable):
            return fields(name, verdict: "insufficient", work: sourceBytes, reserve: reserve(required, sourceBytes),
                          required: required, usable: usable, capacity: .read)
        case .capacityUnknown(let required):
            return fields(name, verdict: "capacityUnknown", work: sourceBytes, reserve: reserve(required, sourceBytes),
                          required: required, usable: nil, capacity: .unreadable)
        case .invalidEstimate:
            let reason: ImportCopyRefusalReason = sourceBytes == nil ? .sourceSizeUnknown : (refusal ?? .invalidEstimate)
            return fields(name, verdict: "invalidEstimate", work: sourceBytes, reserve: nil, required: nil, usable: nil,
                          capacity: .unused, extra: ["reason=\(token(reason))"])
        }
    }

    // MARK: C1 / C2 / C3 / CR

    /// One coordinator boundary decision, from the checker's own result.
    static func boundaryFields(_ result: ImportBoundaryCheckResult, simulatedCapacity: Bool, project: String) -> String {
        let name = token(result.boundary)
        let tag = ["project=\(project)"]
        func source(_ fallback: CapacitySource) -> CapacitySource { simulatedCapacity ? .simulated : fallback }
        switch result.outcome {
        case .sufficient(let requirement, let usable):
            return fields(name, verdict: "sufficient", requirement: requirement, usable: usable, capacity: source(.read), extra: tag)
        case .insufficient(let requirement, let usable):
            return fields(name, verdict: "insufficient", requirement: requirement, usable: usable, capacity: source(.read), extra: tag)
        case .capacityUnknown(let requirement):
            return fields(name, verdict: "capacityUnknown", requirement: requirement, usable: nil, capacity: source(.unreadable), extra: tag)
        case .invalidEstimate:
            return fields(name, verdict: "invalidEstimate", work: nil, reserve: nil, required: nil, usable: nil, capacity: .notRead, extra: tag)
        case .invalidBoundaryState(let problem):
            return fields(name, verdict: "invalidBoundaryState", work: nil, reserve: nil, required: nil, usable: nil, capacity: .notRead,
                          extra: tag + ["problem=\(problem)"])
        }
    }

    /// The boundary's capacity reader was cancelled: no decision was produced.
    static func cancelledFields(_ boundary: ImportAttemptBoundary, project: String) -> String {
        fields(token(boundary), verdict: "cancelled", work: nil, reserve: nil, required: nil, usable: nil, capacity: .notRead,
               extra: ["project=\(project)"])
    }

    // MARK: Formatting

    private static func fields(_ boundary: String, verdict: String, requirement: ImportStorageRequirement, usable: Int64?,
                               capacity: CapacitySource, extra: [String]) -> String {
        fields(boundary, verdict: verdict, work: requirement.additionalBytes, reserve: requirement.reserveBytes,
               required: requirement.requiredBytes, usable: usable, capacity: capacity,
               extra: ["output=\(requirement.outputBytes)", "metadata=\(requirement.metadataBytes)"] + extra)
    }

    private static func fields(_ boundary: String, verdict: String, work: Int64?, reserve: Int64?, required: Int64?, usable: Int64?,
                               capacity: CapacitySource, extra: [String] = []) -> String {
        (["boundary=\(boundary)", "verdict=\(verdict)", "work=\(value(work))", "reserve=\(value(reserve))",
          "required=\(value(required))", "usable=\(value(usable))", "capacity=\(capacity.rawValue)"] + extra)
            .joined(separator: " ")
    }

    /// C0 / C0a requirements are `source + reserve` (`ImportCopyAdmission.check`), so the reserve the decision used is
    /// `required - source`; unknown when the source size is.
    private static func reserve(_ required: Int64, _ sourceBytes: Int64?) -> Int64? {
        sourceBytes.map { required - $0 }
    }

    private static func value(_ bytes: Int64?) -> String { bytes.map(String.init) ?? "unknown" }

    private static func token(_ boundary: ImportAttemptBoundary) -> String {
        switch boundary {
        case .c1BeforePreparation: return "C1"
        case .c2BeforeNormalizationItem: return "C2"
        case .c3BeforeMaterialization: return "C3"
        case .crBeforeRetry: return "CR"
        }
    }

    private static func token(_ reason: ImportCopyRefusalReason) -> String {
        switch reason {
        case .sourceSizeUnknown: return "sourceSizeUnknown"
        case .admissionUnavailable: return "admissionUnavailable"
        case .insufficient: return "insufficient"
        case .capacityUnknown: return "capacityUnknown"
        case .invalidEstimate: return "invalidEstimate"
        }
    }
}
#endif
