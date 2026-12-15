import CoreMedia
import Foundation
import QuartzCore

/// How the preview finds the display refresh where a UI change becomes visible. Production uses
/// `.presentation`; DEBUG builds can pick the earlier variants with `-previewSyncMode=baseline|updateLink`
/// so they can be measured against each other on the same device, project and build.
enum PreviewSyncMode: String, Sendable {
    /// `CADisplayLink.targetTimestamp`; the follow scroll starts from the strip's `onChange` (79724b9).
    case baseline
    /// `UIUpdateInfo.estimatedPresentationTime` (UIUpdateLink); follow scroll from `onChange`.
    case updateLink
    /// As `updateLink`, and the follow scroll is issued in the same UI update as the selection.
    case presentation

    nonisolated static let current: PreviewSyncMode = {
        #if DEBUG
        let prefix = "-previewSyncMode="
        if let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }),
           let mode = PreviewSyncMode(rawValue: String(argument.dropFirst(prefix.count))) {
            return mode
        }
        #endif
        return .presentation
    }()

    var usesUpdateLink: Bool { self != .baseline }
    var followsInSameUpdate: Bool { self == .presentation }
}

/// DEBUG-only timing trace of preview ↔ timeline synchronisation (owner iPhone 12 report 2026-12-15).
/// Enabled only by the launch argument `-previewSyncTrace`; appends one JSON object per line to
/// `tmp/preview-sync-trace.jsonl` in the app container. Times are host-clock seconds (`CACurrentMediaTime`).
/// Records no media content and no paths beyond the app's own temporary file. Release builds compile it away.
@MainActor
enum PreviewSyncTrace {
    /// Host time of the refresh the latest display callback predicted (set only while tracing).
    static var predictedPresentation: CFTimeInterval = 0

    #if DEBUG
    nonisolated static let isEnabled = ProcessInfo.processInfo.arguments.contains("-previewSyncTrace")
    private static var handle: FileHandle?

    /// `clip` is one-based in the playback order.
    static func record(_ event: String, clip: Int, host: CFTimeInterval = CACurrentMediaTime()) {
        guard isEnabled else { return }
        write(["event": event, "clip": clip, "host": host])
    }

    /// Which sync variant and display callback a playback run uses.
    static func recordMode(_ mode: String) {
        guard isEnabled else { return }
        write(["event": "mode", "mode": mode, "clip": 0, "host": CACurrentMediaTime()])
    }

    /// Host time at which the player's timebase reaches `itemTime` (valid while the rate stays constant).
    static func hostTime(of itemTime: CMTime, timebase: CMTimebase) -> CFTimeInterval {
        CMSyncConvertTime(itemTime, from: timebase, to: CMClockGetHostTimeClock()).seconds
    }

    private static func write(_ object: [String: Any]) {
        if handle == nil {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("preview-sync-trace.jsonl")
            if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
            handle = try? FileHandle(forWritingTo: url)
            _ = try? handle?.seekToEnd()
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return }
        try? handle?.write(contentsOf: data + Data("\n".utf8))
    }

    #else
    nonisolated static let isEnabled = false
    static func record(_ event: String, clip: Int, host: CFTimeInterval = 0) {}
    static func recordMode(_ mode: String) {}
    static func hostTime(of itemTime: CMTime, timebase: CMTimebase) -> CFTimeInterval { 0 }
    #endif
}
