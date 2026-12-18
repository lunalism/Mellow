import AVFoundation
import Foundation
import QuartzCore

/// DEBUG-only performance trace of the ADR-058 range step (owner iPhone 12 report 2026-12-18: blank filmstrip,
/// late preview response). Enabled only by the launch argument `-rangePerfTrace`; appends one JSON object per line
/// to `tmp/range-perf-trace.jsonl` in the app container, at most `maximumEvents` lines per launch.
///
/// Privacy: records no file names, paths, media content or device identifiers — a source is its position in the
/// range session and its duration; times are host-clock seconds (`CACurrentMediaTime`). Release builds compile every
/// entry point to an empty function.
@MainActor
enum RangePerfTrace {
    /// Which implementation produced the trace (compared on the same device and footage).
    static let variant = "optimized"

    #if DEBUG
    nonisolated static let isEnabled = ProcessInfo.processInfo.arguments.contains("-rangePerfTrace")
    static let maximumEvents = 50_000
    private static var count = 0
    private static var handle: FileHandle?
    private static var peakFootprint: UInt64 = 0

    static func record(_ event: String, _ fields: @autoclosure () -> [String: Any] = [:]) {
        guard isEnabled, count < maximumEvents else { return }
        count += 1
        var object = fields()
        object["event"] = event
        object["host"] = CACurrentMediaTime()
        let footprint = currentFootprint()
        peakFootprint = max(peakFootprint, footprint)
        object["memMB"] = Double(footprint) / 1_048_576
        object["peakMB"] = Double(peakFootprint) / 1_048_576
        if count == 1 { object["variant"] = variant }
        write(object)
    }

    /// The process's physical footprint (what iOS counts against the memory limit).
    private static func currentFootprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var size = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &size) }
        }
        return result == KERN_SUCCESS ? info.phys_footprint : 0
    }

    private static func write(_ object: [String: Any]) {
        if handle == nil {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("range-perf-trace.jsonl")
            if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
            handle = try? FileHandle(forWritingTo: url)
            _ = try? handle?.seekToEnd()
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return }
        try? handle?.write(contentsOf: data + Data("\n".utf8))
    }

    #else
    nonisolated static let isEnabled = false
    @inline(__always) static func record(_ event: String, _ fields: @autoclosure () -> [String: Any] = [:]) {}
    #endif
}

#if DEBUG
/// DEBUG-only frame probe for the range preview player (only while `-rangePerfTrace` is on): a video output on the
/// current item and a display link that runs only while a measurement is pending.
///
/// INDIRECT measurement: `frame` is the first display tick at which the player's video output had a new decoded frame
/// for the item time (after a seek, or once playback runs), timed at that tick's target refresh. The layer shows the
/// same frame at about that refresh; the output is polled once per refresh, so the error is up to one refresh (16.7 ms
/// at 60 Hz) late. Seek completion (`seekDone`) is recorded separately.
@MainActor
final class RangeFrameProbe {
    private weak var player: AVPlayer?
    private var output: AVPlayerItemVideoOutput?
    private var itemObservation: NSKeyValueObservation?
    private var statusObservation: NSKeyValueObservation?
    private var link: CADisplayLink?
    private var pending: (kind: String, seq: Int, start: CFTimeInterval)?

    init?(player: AVPlayer?) {
        guard RangePerfTrace.isEnabled, let player else { return nil }
        self.player = player
        itemObservation = player.observe(\.currentItem, options: [.initial, .new]) { [weak self] player, _ in
            MainActor.assumeIsolated { self?.attach(to: player.currentItem) }
        }
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { player, _ in
            MainActor.assumeIsolated {
                switch player.timeControlStatus {
                case .playing: RangePerfTrace.record("player", ["status": "playing"])
                case .paused: RangePerfTrace.record("player", ["status": "paused"])
                case .waitingToPlayAtSpecifiedRate:
                    RangePerfTrace.record("player", ["status": "waiting", "reason": player.reasonForWaitingToPlay?.rawValue ?? "none"])
                @unknown default: break
                }
            }
        }
    }

    private func attach(to item: AVPlayerItem?) {
        output = nil
        guard let item else { return }
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        self.output = output
    }

    /// Waits for the next new frame (`kind`: "seek" or "play"), recorded with `seq` and the latency from `start`.
    func expectFrame(_ kind: String, seq: Int, start: CFTimeInterval = CACurrentMediaTime()) {
        pending = (kind, seq, start)
        if link == nil {
            let link = CADisplayLink(target: DisplayTarget(self), selector: #selector(DisplayTarget.tick(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    func stop() {
        pending = nil
        link?.invalidate()
        link = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        guard let pending, let output, let player else { return stop() }
        if pending.kind == "play", player.timeControlStatus != .playing { return }
        let itemTime = output.itemTime(forHostTime: CACurrentMediaTime())
        guard output.hasNewPixelBuffer(forItemTime: itemTime) else {
            if CACurrentMediaTime() - pending.start > 5 {
                RangePerfTrace.record("frameTimeout", ["kind": pending.kind, "seq": pending.seq])
                stop()
            }
            return
        }
        _ = output.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: nil)
        RangePerfTrace.record("frame", ["kind": pending.kind, "seq": pending.seq, "itemTime": itemTime.seconds,
                                         "ms": (link.targetTimestamp - pending.start) * 1000, "indirect": true])
        stop()
    }

    private final class DisplayTarget: NSObject {
        weak var probe: RangeFrameProbe?
        init(_ probe: RangeFrameProbe) { self.probe = probe }
        @objc func tick(_ link: CADisplayLink) { MainActor.assumeIsolated { probe?.tick(link) } }
    }
}
#endif
