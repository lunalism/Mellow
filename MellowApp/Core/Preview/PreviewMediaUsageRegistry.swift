import Foundation

/// Active Media Usage of preview (ARCHITECTURE §46, ADR-021 / ADR-039): every committed file a preview
/// composition is being built from or played from is registered under a token until the player has let
/// go of it. Deferred physical cleanup waits (bounded) on `awaitIdle`, so a file is never removed under a
/// live player.
actor PreviewMediaUsageRegistry: ProjectMediaConsumerGating {
    private var usages: [UUID: Set<RelativeMediaPath>] = [:]

    func register(_ paths: Set<RelativeMediaPath>, token: UUID) {
        usages[token] = paths
    }

    /// Idempotent: releasing an unknown or already released token is a no-op.
    func release(_ token: UUID) {
        usages[token] = nil
    }

    var activeTokenCount: Int { usages.count }

    func isInUse(_ path: RelativeMediaPath) -> Bool {
        usages.values.contains { $0.contains(path) }
    }

    func awaitIdle(for paths: Set<RelativeMediaPath>, timeout: Duration) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while usages.values.contains(where: { !$0.isDisjoint(with: paths) }) {
            guard clock.now < deadline, !Task.isCancelled else { return false }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }
}

/// Every media reader the cleanup coordinator must wait for (thumbnails, preview; export later).
struct CompositeProjectMediaConsumers: ProjectMediaConsumerGating {
    let consumers: [any ProjectMediaConsumerGating]

    func awaitIdle(for paths: Set<RelativeMediaPath>, timeout: Duration) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        for consumer in consumers {
            let remaining = max(.zero, clock.now.duration(to: deadline))
            guard await consumer.awaitIdle(for: paths, timeout: remaining) else { return false }
        }
        return true
    }
}
