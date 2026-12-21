import Foundation

/// Result of the Export storage precheck (ADR-060, ADR-024 fail-closed). Only `.sufficient` lets an Export start.
enum ExportStorageCheck: Equatable, Sendable {
    case sufficient(requiredBytes: Int64)
    case insufficient(requiredBytes: Int64, usableBytes: Int64)
    /// The volume's usable capacity could not be read.
    case capacityUnknown(requiredBytes: Int64)
    /// Invalid duration or arithmetic overflow.
    case invalidEstimate

    var isSufficient: Bool {
        if case .sufficient = self { return true }
        return false
    }
}

/// ADR-060 initial Export storage requirement: `estimated output × 2 + 256 MiB`. The × 2 covers the fast-start
/// rewrite's temporary copy and, after success, keeping the result while Photos gets its own copy (ADR-061).
///
/// The estimate's constants (VBR allowance 1.25, header allowance 1 MiB) are owner-approved (2026-12-21, ADR-060); they
/// live only here, and every result's manifest records the estimate next to the actual size for device comparison.
enum ExportStorageEstimator {
    /// ADR-060 Export reserve (268,435,456 B). Same value as the ADR-050 Import reserve, but a separate policy.
    static let reserveBytes: Int64 = 256 * 1024 * 1024
    /// VBR allowance (owner-approved 2026-12-21): margin for the encoder exceeding its average bitrate.
    static let variableBitRateMargin = 1.25
    /// Header allowance (owner-approved 2026-12-21): container / sample-table bytes.
    static let headerAllowanceBytes: Int64 = 1024 * 1024
    /// Longer than any plausible Project (24 h): anything above is treated as an invalid estimate.
    static let maximumDurationSeconds = 86_400.0

    enum EstimateError: Error, Equatable { case invalidDuration, overflow }

    /// `duration × (video + audio bitrate) / 8 × margin + header`, rounded up.
    static func estimatedOutputBytes(durationSeconds: Double) throws -> Int64 {
        guard durationSeconds.isFinite, durationSeconds > 0, durationSeconds <= maximumDurationSeconds else {
            throw EstimateError.invalidDuration
        }
        let bitsPerSecond = Double(ExportProfile.videoAverageBitRate + ExportProfile.audioBitRate)
        let media = (durationSeconds * bitsPerSecond / 8 * variableBitRateMargin).rounded(.up)
        guard media.isFinite, media < Double(Int64.max / 4) else { throw EstimateError.overflow }
        let (total, overflow) = Int64(media).addingReportingOverflow(headerAllowanceBytes)
        guard !overflow else { throw EstimateError.overflow }
        return total
    }

    /// `estimate × 2 + reserve`, overflow-checked.
    static func requiredBytes(estimatedOutputBytes estimate: Int64) throws -> Int64 {
        guard estimate >= 0 else { throw EstimateError.invalidDuration }
        let (doubled, o1) = estimate.multipliedReportingOverflow(by: 2)
        let (required, o2) = doubled.addingReportingOverflow(reserveBytes)
        guard !o1, !o2 else { throw EstimateError.overflow }
        return required
    }

    /// The precheck for a snapshot of `durationSeconds` against the usable capacity (nil = unreadable). Equality passes.
    static func check(durationSeconds: Double, usableCapacityBytes: Int64?) -> ExportStorageCheck {
        guard let estimate = try? estimatedOutputBytes(durationSeconds: durationSeconds),
              let required = try? requiredBytes(estimatedOutputBytes: estimate) else { return .invalidEstimate }
        guard let usable = usableCapacityBytes, usable >= 0 else { return .capacityUnknown(requiredBytes: required) }
        return usable >= required ? .sufficient(requiredBytes: required) : .insufficient(requiredBytes: required, usableBytes: usable)
    }

    /// The usable capacity of the volume holding `location`, read fresh (same lookup as the Import admission).
    static func usableCapacity(forVolumeOf location: URL) -> Int64? {
        ImportCopyAdmission.usableCapacity(forVolumeOf: location)
    }
}
