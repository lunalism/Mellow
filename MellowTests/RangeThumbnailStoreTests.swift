import AVFoundation
import CoreGraphics
import XCTest
@testable import Mellow

/// Holds every frame request until the test answers it; records what was asked (owner iPhone 12 report 2026-12-18).
actor ControlledFrameGenerator: RangeFrameGenerating {
    struct Call: Equatable {
        let id: Int
        let url: URL
        let time: Double
        let before: Double
        let after: Double
    }

    private(set) var calls: [Call] = []
    private var waiting: [(call: Call, continuation: CheckedContinuation<(image: CGImage, actualTime: CMTime), Error>)] = []
    private var cancelledEarly: Set<Int> = []
    private(set) var cancelled: [Call] = []
    private(set) var peakWaiting = 0
    private var nextID = 0

    var waitingCalls: [Call] { waiting.map(\.call) }

    nonisolated func frame(from asset: AVURLAsset, at time: CMTime, before: CMTime, after: CMTime) async throws -> (image: CGImage, actualTime: CMTime) {
        let id = await reserveID()
        return try await withTaskCancellationHandler {
            try await enqueue(Call(id: id, url: asset.url, time: time.seconds, before: before.seconds, after: after.seconds))
        } onCancel: {
            Task { await self.cancel(id) }
        }
    }

    private func reserveID() -> Int {
        nextID += 1
        return nextID
    }

    private func enqueue(_ call: Call) async throws -> (image: CGImage, actualTime: CMTime) {
        calls.append(call)
        if cancelledEarly.remove(call.id) != nil { throw CancellationError() }
        return try await withCheckedThrowingContinuation { continuation in
            waiting.append((call, continuation))
            peakWaiting = max(peakWaiting, waiting.count)
        }
    }

    private func cancel(_ id: Int) {
        guard let index = waiting.firstIndex(where: { $0.call.id == id }) else {
            cancelledEarly.insert(id)
            return
        }
        let entry = waiting.remove(at: index)
        cancelled.append(entry.call)
        entry.continuation.resume(throwing: CancellationError())
    }

    /// Answers the oldest waiting request with a frame at its asked time (+ `offset`).
    @discardableResult
    func completeOldest(offset: Double = 0) -> Call? {
        guard !waiting.isEmpty else { return nil }
        let entry = waiting.removeFirst()
        entry.continuation.resume(returning: (RangeThumbnailStoreTests.image(), CMTime(seconds: entry.call.time + offset, preferredTimescale: 600)))
        return entry.call
    }

    @discardableResult
    func failOldest() -> Call? {
        guard !waiting.isEmpty else { return nil }
        let entry = waiting.removeFirst()
        entry.continuation.resume(throwing: NSError(domain: AVFoundationErrorDomain, code: AVError.Code.decodeFailed.rawValue))
        return entry.call
    }

    /// Answers every request that is waiting now (and those that arrive while answering, up to `limit`).
    func completeAll(limit: Int = 200) async {
        var count = 0
        while count < limit {
            if completeOldest() == nil {
                try? await Task.sleep(for: .milliseconds(5))
                if waiting.isEmpty { return }
                continue
            }
            count += 1
            await Task.yield()
        }
    }
}

@MainActor
final class RangeThumbnailStoreTests: XCTestCase {
    private var generator: ControlledFrameGenerator!
    private var store: RangeThumbnailStore!
    private let a = ImportCandidateID(), b = ImportCandidateID(), c = ImportCandidateID(), d = ImportCandidateID(), e = ImportCandidateID()

    override func setUp() async throws {
        generator = ControlledFrameGenerator()
        store = RangeThumbnailStore(generator: generator, retryDelay: { _ in .milliseconds(1) })
    }

    nonisolated static func image() -> CGImage {
        let context = CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 8,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        return context.makeImage()!
    }

    private func url(_ id: ImportCandidateID) -> URL {
        URL(fileURLWithPath: "/tmp/range-\(id.rawValue.uuidString).mov")
    }

    private func demand(_ id: ImportCandidateID, slots: ClosedRange<Int> = 0...7, selected: ClosedRange<Double> = 0...5,
                        duration: Double = 30) -> RangeThumbnailStore.Demand {
        RangeThumbnailStore.Demand(source: id, url: url(id), duration: duration, visibleSlots: slots, selected: selected)
    }

    /// Lets queued work reach the generator (or settle).
    private func drain() async {
        for _ in 0..<20 {
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    private func loadEverything() async {
        for _ in 0..<40 {
            await generator.completeAll()
            await drain()
            if store.outstanding == 0 { return }
        }
    }

    // MARK: Source identity (the confirmed defect)

    func testSecondSourceWithTheSameSlotsLoadsItsOwnFramesAndNeverShowsTheFirst() async {
        store.update(demand(a))
        await loadEverything()
        XCTAssertEqual(store.visibleProgress.loaded, 8)

        store.update(demand(b))
        XCTAssertEqual(store.visibleProgress.loaded, 0, "the previous source's frames are not this source's")
        for slot in 0...7 { XCTAssertNil(store.image(RangeThumbnailKey(source: b, slot: slot))) }
        await loadEverything()
        XCTAssertEqual(store.visibleProgress.loaded, 8, "no permanent blank cells after moving to the next video")
        let calls = await generator.calls
        XCTAssertEqual(calls.filter { $0.url == url(b) }.count, 8)
    }

    func testLateResultFromThePreviousSourceIsDropped() async {
        store.update(demand(a))
        await drain()
        let waitingForA = await generator.waitingCalls
        XCTAssertFalse(waitingForA.isEmpty)
        store.update(demand(b))
        await generator.completeAll()
        await drain()
        for slot in 0...7 { XCTAssertNil(store.image(RangeThumbnailKey(source: a, slot: slot)), "a cancelled request is never stored") }
        await loadEverything()
        XCTAssertEqual(store.visibleProgress.loaded, 8)
        XCTAssertEqual(store.visibleProgress.visible, 8)
    }

    func testReturningToThePreviousSourceShowsItsCellsAgain() async {
        store.update(demand(a))
        await loadEverything()
        store.update(demand(b))
        await loadEverything()
        store.update(demand(a))
        XCTAssertEqual(store.visibleProgress.loaded, 8, "kept within the memory budget, still keyed by source")
    }

    func testRapidNavigationAcrossFiveSourcesEndsWithOnlyTheCurrentSource() async {
        for id in [a, b, c, d, e, d, c, b, c] {
            store.update(demand(id))
            await drain()
        }
        await loadEverything()
        XCTAssertEqual(store.visibleProgress.loaded, 8)
        XCTAssertEqual(store.outstanding, 0)
        let peak = await generator.peakWaiting
        XCTAssertLessThanOrEqual(peak, 2, "never more than two frames decoding at once")
    }

    // MARK: Scheduling

    func testConcurrencyFollowsActivityAndTheSelectedRangeGoesFirst() async {
        store.update(demand(a, slots: 0...15, selected: 5...10))
        await drain()
        var waiting = await generator.waitingCalls
        XCTAssertEqual(waiting.count, 2, "idle: two at once")
        XCTAssertTrue(waiting.allSatisfy { $0.time > 5 && $0.time < 10 }, "inside the selected range first: \(waiting.map(\.time))")
        let middleSlots = Set(waiting.map { Int(($0.time * RangeThumbnailStore.slotsPerSecond).rounded(.down)) })
        XCTAssertEqual(middleSlots, [9, 10], "nearest the range middle (7.5 s) first; equal distance: the earlier cell")

        store.setActivity(.interacting)
        await generator.completeOldest()
        await generator.completeOldest()
        await drain()
        waiting = await generator.waitingCalls
        XCTAssertEqual(waiting.count, 0, "nothing new starts while the user drags")

        store.setActivity(.playing)
        await drain()
        waiting = await generator.waitingCalls
        XCTAssertEqual(waiting.count, 1, "one at a time while the preview plays")

        store.setActivity(.idle)
        await drain()
        waiting = await generator.waitingCalls
        XCTAssertEqual(waiting.count, 2)
    }

    func testCellsThatLeaveTheViewAreCancelledAndNeverStored() async {
        store.update(demand(a, slots: 0...7))
        await drain()
        let first = await generator.waitingCalls
        XCTAssertEqual(first.count, 2)
        store.update(demand(a, slots: 30...37, selected: 22...27))
        await drain()
        let cancelled = await generator.cancelled
        XCTAssertEqual(Set(cancelled.map(\.id)), Set(first.map(\.id)))
        await loadEverything()
        for slot in 0...7 { XCTAssertNil(store.image(RangeThumbnailKey(source: a, slot: slot))) }
        XCTAssertEqual(store.visibleProgress.loaded, 8)
    }

    func testRequestsStayInsideTheirCellAndAnOutsideFrameFallsBackToExactExtraction() async {
        store.update(demand(a, slots: 3...3))
        await drain()
        let call = await generator.waitingCalls.first!
        let window = RangeThumbnailStore.window(slot: 3, duration: 30)
        XCTAssertEqual(call.time, window.target, accuracy: 1.0 / 600)
        XCTAssertGreaterThanOrEqual(call.time - call.before, window.start - 1.0 / 600)
        XCTAssertLessThanOrEqual(call.time + call.after, window.end + 1.0 / 600)
        XCTAssertGreaterThan(call.before, 0.3, "a bounded, non-zero tolerance (not keyframes only)")

        await generator.completeOldest(offset: 0.6)   // a frame from the next cell
        await drain()
        XCTAssertNil(store.image(RangeThumbnailKey(source: a, slot: 3)), "an outside frame is not used")
        let fallback = await generator.waitingCalls.first!
        XCTAssertEqual(fallback.before, 0)
        XCTAssertEqual(fallback.after, 0)
        await generator.completeOldest()
        await drain()
        XCTAssertNotNil(store.image(RangeThumbnailKey(source: a, slot: 3)))
    }

    // MARK: Failures

    func testFailedCellIsRetriedThenShownAsPlaceholderAndRecoversWhenTheFilmstripRests() async {
        store.update(demand(a, slots: 0...0))
        for _ in 0..<RangeThumbnailStore.maximumAttempts {
            await drain()
            let failedCall = await generator.failOldest()
            XCTAssertNotNil(failedCall)
        }
        await drain()
        let key = RangeThumbnailKey(source: a, slot: 0)
        XCTAssertTrue(store.failed.contains(key))
        XCTAssertNil(store.image(key))
        XCTAssertEqual(store.visibleProgress.loaded, 0, "a placeholder never counts as a thumbnail")
        XCTAssertEqual(store.visibleProgress.failed, 1)
        let attemptsSoFar = await generator.calls.count
        XCTAssertEqual(attemptsSoFar, RangeThumbnailStore.maximumAttempts)

        store.setActivity(.interacting)
        store.setActivity(.idle)
        await drain()
        await generator.completeOldest()
        await drain()
        XCTAssertNotNil(store.image(key), "tried again when the filmstrip came to rest")
        XCTAssertFalse(store.failed.contains(key))
    }

    func testFailedCellGetsANewRoundWhenItsSourceIsShownAgain() async {
        store.update(demand(a, slots: 0...0))
        for _ in 0..<RangeThumbnailStore.maximumAttempts {
            await drain()
            await generator.failOldest()
        }
        await drain()
        store.update(demand(b, slots: 0...0))
        await loadEverything()
        store.update(demand(a, slots: 0...0))
        await loadEverything()
        XCTAssertNotNil(store.image(RangeThumbnailKey(source: a, slot: 0)))
    }

    func testMemoryStaysWithinTheBudget() async {
        for window in stride(from: 0, to: 200, by: 10) {
            store.update(demand(a, slots: window...(window + 9), selected: Double(window) / 1.4...Double(window) / 1.4 + 5, duration: 200))
            await loadEverything()
        }
        XCTAssertLessThanOrEqual(store.images.count, RangeThumbnailStore.capacity)
        XCTAssertEqual(store.visibleProgress.loaded, 10, "the visible cells are the most recent ones")
    }

    func testResetCancelsEverything() async {
        store.update(demand(a))
        await drain()
        store.reset()
        await drain()
        let cancelled = await generator.cancelled
        XCTAssertEqual(cancelled.count, 2)
        XCTAssertEqual(store.outstanding, 0)
        XCTAssertTrue(store.images.isEmpty)
    }
}

/// Real decoding of a modern-iPhone-like source (10-bit HEVC HLG / Rec.2020, ~0.9 s between keyframes, slightly variable
/// frame timing, brightness rising over time) through the production frame generator and store.
@MainActor
final class RangeFilmstripMediaTests: XCTestCase {
    /// Frame durations alternate 1000 / 1020 (timescale 30 000): ~29.7 fps, variable.
    nonisolated static func writeLongGOPHLG(to url: URL, seconds: Double) async throws {
        try? FileManager.default.removeItem(at: url)
        let width = 360, height = 640
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_2020,
                                        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_2100_HLG,
                                        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_2020],
            AVVideoCompressionPropertiesKey: [AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String,
                                              AVVideoMaxKeyFrameIntervalKey: 27,
                                              AVVideoAllowFrameReorderingKey: true]])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        var pts: CMTimeValue = 0
        let frames = Int(seconds * 29.7)
        for frame in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
            guard let pool = adaptor.pixelBufferPool else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
            var created: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &created)
            guard let buffer = created else { throw CocoaError(.fileWriteUnknown) }
            CVPixelBufferLockBaseAddress(buffer, [])
            for plane in 0..<2 {
                let base = CVPixelBufferGetBaseAddressOfPlane(buffer, plane)!.assumingMemoryBound(to: UInt16.self)
                let count = CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) / 2 * CVPixelBufferGetHeightOfPlane(buffer, plane)
                let code: UInt16 = plane == 0 ? UInt16(100 + 800 * frame / frames) : 512
                for index in 0..<count { base[index] = code << 6 }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: pts, timescale: 30_000)) else {
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
            pts += frame % 2 == 0 ? 1000 : 1020
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    private static func brightness(_ image: CGImage) -> Double {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Double(pixel[0]) + Double(pixel[1]) + Double(pixel[2])) / 3
    }

    func testRealLongGOPHLGSourceFillsEveryVisibleCellInOrder() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("range-hlg-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        try await Self.writeLongGOPHLG(to: url, seconds: 9)
        let duration = try await AVURLAsset(url: url).load(.duration).seconds

        // Every cell's own frame: inside its cell, and later cells are brighter (time-varying content, right order).
        let asset = AVURLAsset(url: url)
        var levels: [Double] = []
        let slots = 0...Int(duration * RangeThumbnailStore.slotsPerSecond)
        for slot in slots where Double(slot) / RangeThumbnailStore.slotsPerSecond < duration {
            let window = RangeThumbnailStore.window(slot: slot, duration: duration)
            let frame = try await RangeThumbnailStore.extract(generator: AVRangeFrameGenerator(), asset: asset, window: window)
            XCTAssertTrue(RangeThumbnailStore.isInside(frame.actualTime, window),
                          "slot \(slot): \(frame.actualTime.seconds) outside \(window.start)–\(window.end)")
            levels.append(Self.brightness(frame.image))
        }
        XCTAssertGreaterThan(levels.count, 10)
        for (earlier, later) in zip(levels, levels.dropFirst()) {
            XCTAssertLessThan(earlier, later + 0.5, "cells follow source time: \(levels)")
        }
        XCTAssertGreaterThan(levels.last! - levels.first!, 40, "visibly different frames: \(levels)")

        // The store fills every visible cell of the real source, two at a time at most.
        let store = RangeThumbnailStore()
        let source = ImportCandidateID()
        store.update(.init(source: source, url: url, duration: duration, visibleSlots: -1...11, selected: 0...5))
        let deadline = Date().addingTimeInterval(20)
        while store.visibleProgress.loaded < store.visibleProgress.visible, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(store.visibleProgress.loaded, store.visibleProgress.visible)
        XCTAssertEqual(store.visibleProgress.failed, 0)
        XCTAssertLessThanOrEqual(store.peakInFlight, 2)
    }
}
