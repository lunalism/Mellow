import Foundation

/// What Mellow durably knows about one export result's Photos save (ADR-025 / ADR-061). `saveRequested` is written
/// before the Photos change request and replaced when its outcome arrives, so a process that died in between leaves
/// `saveRequested` behind: the outcome is unknown, never reported as saved and never retried silently.
enum ExportPhotosRecord: String, Codable, Sendable {
    case notSaved
    case saveRequested
    case saveFailed
    case saved
}

/// Sidecar manifest of one successful export (ADR-061 durable identity; no SwiftData schema change). Written only
/// after the output was finished and validated, so a directory without a readable manifest is never a result.
struct ExportManifest: Codable, Hashable, Sendable {
    static let currentVersion = 1
    static let fileName = "manifest.json"

    var version: Int = ExportManifest.currentVersion
    let operationID: UUID
    let projectID: UUID
    /// Identity of the Project state the result was made from (`ExportSnapshot.fingerprint`).
    let fingerprint: String
    let fileName: String
    let byteCount: Int64
    let durationSeconds: Double
    let createdAt: Date
    var photos: ExportPhotosRecord = .notSaved
    /// The storage precheck's estimated output size (ADR-060 formula), kept next to `byteCount` so device runs can
    /// compare estimate and actual size. Nil for results made without an estimate (tests, older manifests).
    var estimatedByteCount: Int64? = nil
}

/// A validated export result on disk.
struct ExportArtifact: Hashable, Sendable {
    let manifest: ExportManifest
    let fileURL: URL
    var operationID: UUID { manifest.operationID }
    /// Unresolved (ADR-025): not known to be in Photos.
    var isUnresolved: Bool { manifest.photos != .saved }
}

/// One render's working directory. Everything the writer creates (the output and its `.sb-*` sidecars) is inside it,
/// so cancel / failure cleanup removes the directory as a whole.
struct ExportOperation: Hashable, Sendable {
    let id: UUID
    let directory: URL
    let outputURL: URL
}

enum ExportArtifactStoreError: Error, Equatable {
    case operationNotLive
    case outputMissing
    case manifestWriteFailed
    case artifactMissing
}

/// What a startup sweep did (logged as counts only).
struct ExportSweepReport: Equatable, Sendable {
    var removedIncomplete = 0
    var removedResolved = 0
    var keptUnresolved = 0
    var removedSidecars = 0
}

/// Export results under `Application Support/Mellow/Exports/<operation UUID>/` (owner-approved 2026-12-21, ADR-025 /
/// ADR-061 U-2 Option B). The only place that creates or removes export files.
///
/// - An operation directory is *live* from `beginOperation` until `commit` or `discard`; live directories are never
///   swept.
/// - A committed result whose Photos save did not succeed is unresolved and is only ever removed by an explicit
///   `discard` (a user decision). The startup sweep keeps it.
/// - A result saved to Photos is resolved; the startup sweep removes it unless this process holds it.
actor ExportArtifactStore {
    static let exportsComponent = "Exports"

    let root: URL
    private let fileManager = FileManager.default
    private var liveOperationIDs: Set<UUID> = []
    /// Committed results the running session still uses (Photos save, share): never swept.
    private var heldOperationIDs: Set<UUID> = []

    /// `root` defaults to `Application Support/Mellow/Exports`; tests inject a temporary directory.
    init(root: URL? = nil) {
        if let root {
            self.root = root
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.root = support.appendingPathComponent("Mellow", isDirectory: true)
                .appendingPathComponent(Self.exportsComponent, isDirectory: true)
        }
    }

    // MARK: Operations

    /// Creates a fresh operation directory with a collision-free file name.
    func beginOperation(now: Date = .now, timeZone: TimeZone = .current) throws -> ExportOperation {
        try ensureRoot()
        let id = UUID()
        let directory = root.appendingPathComponent(id.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: false)
        let name = ExportFileNaming.fileName(for: now, taken: retainedFileNames(), timeZone: timeZone)
        liveOperationIDs.insert(id)
        return ExportOperation(id: id, directory: directory, outputURL: directory.appendingPathComponent(name))
    }

    /// Idempotent: removes the operation directory and everything in it (output, partial output, `.sb-*` sidecars,
    /// manifest). Used for cancel, failure, background cancel, and an explicit user discard of a result.
    func discard(operationID: UUID) {
        liveOperationIDs.remove(operationID)
        heldOperationIDs.remove(operationID)
        let directory = root.appendingPathComponent(operationID.uuidString, isDirectory: true)
        guard fileManager.fileExists(atPath: directory.path) else { return }
        do {
            try fileManager.removeItem(at: directory)
        } catch {
            MellowLog.app.error("Export discard failed op=\(operationID.uuidString.prefix(8), privacy: .public)")
        }
    }

    /// Turns a finished, validated output into a result: sweeps the writer's sidecars, then writes the manifest. The
    /// result is held for this session.
    func commit(_ operation: ExportOperation, projectID: UUID, fingerprint: String, durationSeconds: Double,
                estimatedByteCount: Int64? = nil, now: Date = .now) throws -> ExportArtifact {
        guard liveOperationIDs.contains(operation.id) else { throw ExportArtifactStoreError.operationNotLive }
        removeSidecars(in: operation.directory)
        guard let size = try? fileManager.attributesOfItem(atPath: operation.outputURL.path)[.size] as? NSNumber,
              size.int64Value > 0 else { throw ExportArtifactStoreError.outputMissing }
        let manifest = ExportManifest(operationID: operation.id, projectID: projectID, fingerprint: fingerprint,
                                      fileName: operation.outputURL.lastPathComponent, byteCount: size.int64Value,
                                      durationSeconds: durationSeconds, createdAt: now, estimatedByteCount: estimatedByteCount)
        try write(manifest, in: operation.directory)
        liveOperationIDs.remove(operation.id)
        heldOperationIDs.insert(operation.id)
        return ExportArtifact(manifest: manifest, fileURL: operation.outputURL)
    }

    /// Records the Photos state of a result.
    func setPhotos(_ record: ExportPhotosRecord, operationID: UUID) throws -> ExportArtifact {
        guard var artifact = artifact(operationID: operationID) else { throw ExportArtifactStoreError.artifactMissing }
        var manifest = artifact.manifest
        manifest.photos = record
        try write(manifest, in: artifact.fileURL.deletingLastPathComponent())
        artifact = ExportArtifact(manifest: manifest, fileURL: artifact.fileURL)
        return artifact
    }

    func hold(operationID: UUID) { heldOperationIDs.insert(operationID) }
    func release(operationID: UUID) { heldOperationIDs.remove(operationID) }

    /// The user chose to discard every result that is not known to be in Photos (the unsaved-result warning before a
    /// Project is replaced or deleted). Operations still rendering are left alone. Returns how many were removed.
    @discardableResult
    func discardUnresolved() -> Int {
        discardUnresolved(operationIDs: nil)
    }

    /// Discards exactly the given results — the ones the user was warned about — if they are still unresolved; a result
    /// made later (e.g. in the replacement Project) or one that reached Photos meanwhile is kept (ADR-061 D1).
    @discardableResult
    func discardUnresolved(operationIDs: Set<UUID>?) -> Int {
        var removed = 0
        for artifact in unresolvedArtifacts() where !liveOperationIDs.contains(artifact.operationID)
            && operationIDs.map({ $0.contains(artifact.operationID) }) ?? true {
            discard(operationID: artifact.operationID)
            removed += 1
        }
        return removed
    }

    // MARK: Queries

    /// The valid committed result of `operationID`, or nil (no manifest, unreadable, or file missing / wrong size).
    func artifact(operationID: UUID) -> ExportArtifact? {
        validArtifact(in: root.appendingPathComponent(operationID.uuidString, isDirectory: true))
    }

    /// Valid unresolved results (newest first), e.g. to restore after relaunch or reopening the Editor.
    func unresolvedArtifacts() -> [ExportArtifact] {
        operationDirectories().compactMap { validArtifact(in: $0.url) }
            .filter(\.isUnresolved)
            .sorted { $0.manifest.createdAt > $1.manifest.createdAt }
    }

    var liveOperationCount: Int { liveOperationIDs.count }

    // MARK: Startup sweep

    /// Idempotent startup sweep (consistent with the abandoned-workspace sweep): removes operation directories that
    /// are not live and hold no valid result (interrupted renders, partial output, stray sidecars), and resolved
    /// results this process does not hold. Valid unresolved results are kept for recovery (ADR-025); stray `.sb-*`
    /// sidecars next to them are removed. Entries that are not canonical UUID directories are left alone.
    @discardableResult
    func sweep() -> ExportSweepReport {
        var report = ExportSweepReport()
        for entry in operationDirectories() {
            guard !liveOperationIDs.contains(entry.id), !heldOperationIDs.contains(entry.id) else { continue }
            guard let artifact = validArtifact(in: entry.url) else {
                if (try? fileManager.removeItem(at: entry.url)) != nil { report.removedIncomplete += 1 }
                continue
            }
            if artifact.isUnresolved {
                report.removedSidecars += removeSidecars(in: entry.url)
                report.keptUnresolved += 1
            } else if (try? fileManager.removeItem(at: entry.url)) != nil {
                report.removedResolved += 1
            }
        }
        return report
    }

    // MARK: Private

    private func ensureRoot() throws {
        guard !fileManager.fileExists(atPath: root.path) else { return }
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        // Results are re-creatable from the Project and can be large: kept out of device backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var url = root
        try? url.setResourceValues(values)
    }

    private func operationDirectories() -> [(id: UUID, url: URL)] {
        let names = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
        return names.compactMap { name in
            guard let id = ProjectMediaLayout.canonicalUUID(name) else { return nil }
            let url = root.appendingPathComponent(name, isDirectory: true)
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else { return nil }
            return (id, url)
        }
    }

    private func retainedFileNames() -> Set<String> {
        Set(operationDirectories().flatMap { (try? fileManager.contentsOfDirectory(atPath: $0.url.path)) ?? [] }
            .filter { $0.hasSuffix("." + ExportProfile.fileExtension) })
    }

    private func validArtifact(in directory: URL) -> ExportArtifact? {
        let manifestURL = directory.appendingPathComponent(ExportManifest.fileName)
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? Self.decoder.decode(ExportManifest.self, from: data),
              manifest.version == ExportManifest.currentVersion,
              manifest.operationID.uuidString == directory.lastPathComponent,
              !manifest.fileName.contains("/"), manifest.fileName.hasSuffix("." + ExportProfile.fileExtension) else { return nil }
        let file = directory.appendingPathComponent(manifest.fileName)
        guard let size = try? fileManager.attributesOfItem(atPath: file.path)[.size] as? NSNumber,
              size.int64Value == manifest.byteCount else { return nil }
        return ExportArtifact(manifest: manifest, fileURL: file)
    }

    private func write(_ manifest: ExportManifest, in directory: URL) throws {
        do {
            let data = try Self.encoder.encode(manifest)
            try data.write(to: directory.appendingPathComponent(ExportManifest.fileName), options: .atomic)
        } catch {
            throw ExportArtifactStoreError.manifestWriteFailed
        }
    }

    /// Removes `AVAssetWriter`'s `<name>.sb-*` temporary files (spike: left after cancel and sometimes after finish).
    @discardableResult
    private func removeSidecars(in directory: URL) -> Int {
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        var removed = 0
        for name in names where name.contains(".sb-") {
            if (try? fileManager.removeItem(at: directory.appendingPathComponent(name))) != nil { removed += 1 }
        }
        return removed
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
