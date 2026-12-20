import AVFoundation
import XCTest
@testable import Mellow

/// ADR-058 range preview seeking (owner iPhone 12 report 2026-12-18): interactive seeks while dragging, one exact seek
/// on release, chased requests, no redundant seeks, nothing from a previous source.
@MainActor
final class RangePreviewControllerTests: XCTestCase {
    private var engine: ScriptedPreviewEngine!
    private var controller: RangePreviewController!
    private let first = URL(fileURLWithPath: "/tmp/range-first.mov")
    private let second = URL(fileURLWithPath: "/tmp/range-second.mov")

    override func setUp() async throws {
        engine = ScriptedPreviewEngine()
        controller = RangePreviewController(engine: engine)
    }

    private func loaded(range: ClosedRange<Double> = 10...15, playhead: Double = 10) {
        controller.load(first, range: range, playhead: playhead)
        engine.completeSeek()
    }

    private var lastTolerance: (before: Double, after: Double) {
        let last = engine.tolerances.last!
        return (last.before.seconds, last.after.seconds)
    }

    func testDragSeeksAreInteractiveInsideTheRangeAndReleaseSettlesExactly() {
        loaded()
        XCTAssertEqual(lastTolerance.before, 0)
        XCTAssertEqual(lastTolerance.after, 0, "opening a source shows its exact start")

        controller.show(range: 12...17, playhead: 12, precision: .interactive)
        XCTAssertEqual(engine.seeks.last!.seconds, 12, accuracy: 1.0 / 600)
        XCTAssertEqual(lastTolerance.before, 0, "never before the range start")
        XCTAssertEqual(lastTolerance.after, RangePreviewController.interactiveTolerance, accuracy: 1.0 / 600)
        engine.completeSeek()

        controller.settle()
        XCTAssertEqual(engine.seeks.count, 3)
        XCTAssertEqual(engine.seeks.last!.seconds, 12, accuracy: 1.0 / 600, "the selected time itself is never rounded")
        XCTAssertEqual(lastTolerance.before, 0)
        XCTAssertEqual(lastTolerance.after, 0)
        engine.completeSeek()

        controller.settle()
        XCTAssertEqual(engine.seeks.count, 3, "already exact on screen: no second seek")
    }

    func testEndHandleDragNeverShowsAFrameBeyondTheEnd() {
        loaded()
        let end = 14.0
        controller.show(range: 10...end, playhead: end - ImportRangeSelectionSession.endFrameOffset, precision: .interactive)
        XCTAssertEqual(lastTolerance.after, 0, accuracy: 1.0 / 600, "the last frame before the end, never past it")
        XCTAssertEqual(lastTolerance.before, RangePreviewController.interactiveTolerance, accuracy: 1.0 / 600)
    }

    func testRapidDragChasesOnlyTheLatestRequest() {
        controller.load(first, range: 0...5, playhead: 0)
        XCTAssertEqual(engine.seeks.count, 1)
        for start in [1.0, 1.5, 2.0, 2.5] {
            controller.show(range: start...(start + 5), playhead: start, precision: .interactive)
        }
        XCTAssertEqual(engine.seeks.count, 1, "one seek in flight at a time")
        engine.completeSeek()
        XCTAssertEqual(engine.seeks.count, 2)
        XCTAssertEqual(engine.seeks.last!.seconds, 2.5, accuracy: 1.0 / 600, "only the latest intent is issued")
    }

    func testStaleCompletionFromThePreviousSourceChangesNothing() {
        controller.load(first, range: 0...5, playhead: 0)
        controller.load(second, range: 0...5, playhead: 0)
        XCTAssertEqual(engine.loadedSources, [first, second])
        XCTAssertEqual(engine.pendingSeekCount, 2)
        controller.play()
        engine.completeSeek()   // the first source's seek, same target time
        XCTAssertEqual(engine.playCount, 0, "a previous source's completion does not start playback")
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, 1)
    }

    func testPlayAfterReleaseDoesNotSeekAgain() {
        loaded()
        controller.show(range: 11...16, playhead: 11, precision: .interactive)
        engine.completeSeek()
        controller.settle()
        engine.completeSeek()
        let seeks = engine.seeks.count
        controller.play()
        XCTAssertEqual(engine.seeks.count, seeks, "the exact start is already on screen")
        XCTAssertEqual(engine.playCount, 1)
    }

    func testPlayRightAfterDraggingShowsTheExactStartFirst() {
        loaded()
        controller.show(range: 11...16, playhead: 11, precision: .interactive)
        engine.completeSeek()
        controller.play()
        XCTAssertEqual(lastTolerance.before, 0)
        XCTAssertEqual(lastTolerance.after, 0)
        XCTAssertEqual(engine.seeks.last!.seconds, 11, accuracy: 1.0 / 600)
        XCTAssertEqual(engine.playCount, 0, "playback waits for the exact frame")
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, 1)
    }

    func testPlayFromTheEndHandleStartsAtTheRangeStart() {
        loaded()
        controller.show(range: 10...14, playhead: 14 - ImportRangeSelectionSession.endFrameOffset, precision: .interactive)
        engine.completeSeek()
        controller.settle()
        engine.completeSeek()
        controller.play()
        XCTAssertEqual(engine.seeks.last!.seconds, 10, accuracy: 1.0 / 600)
        XCTAssertEqual(controller.time, 10)
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, 1)
    }

    func testResumeAfterPauseNeedsNoSeek() {
        loaded()
        controller.play()
        XCTAssertEqual(engine.playCount, 1)
        engine.currentTime = CMTime(seconds: 12.4, preferredTimescale: 600)
        controller.pause()
        XCTAssertEqual(controller.time, 12.4, accuracy: 1.0 / 600)
        let seeks = engine.seeks.count
        controller.play()
        XCTAssertEqual(engine.seeks.count, seeks)
        XCTAssertEqual(engine.playCount, 2)
    }

    // MARK: Exact frame after a drag (owner iPhone 12 report 2026-12-20)

    func testReleaseIssuesTheExactSeekWithoutWaitingForTheDragSeek() {
        loaded()
        controller.show(range: 12...17, playhead: 12, precision: .interactive)
        XCTAssertEqual(engine.pendingSeekCount, 1, "the drag seek is in flight")
        controller.settle()
        XCTAssertEqual(engine.seeks.count, 3, "the exact seek is issued at once")
        XCTAssertEqual(engine.seeks.last!.seconds, 12, accuracy: 1.0 / 600)
        XCTAssertEqual(lastTolerance.before, 0)
        XCTAssertEqual(lastTolerance.after, 0, "still frame-exact")
        engine.completeSeek(finished: false)            // the cancelled drag seek
        XCTAssertEqual(engine.seeks.count, 3, "a cancelled drag seek issues nothing")
        engine.completeSeek()                           // the exact seek
        controller.settle()
        XCTAssertEqual(engine.seeks.count, 3, "the exact frame is known to be on screen")
    }

    func testCancelledDragSeekCompletingAfterTheExactSeekChangesNothing() {
        loaded()
        controller.show(range: 12...17, playhead: 12, precision: .interactive)
        controller.settle()
        engine.completeLatestSeek()                     // the exact seek finishes first
        engine.completeSeek(finished: false)            // then the superseded drag seek reports late
        controller.play()
        XCTAssertEqual(engine.seeks.count, 3, "the exact start is still known to be on screen")
        XCTAssertEqual(engine.playCount, 1)
    }

    func testRepeatedDragsAndReleasesAlwaysEndOnTheLatestExactFrame() {
        loaded()
        for start in [11.0, 13.0, 12.5] {
            controller.show(range: start...(start + 5), playhead: start, precision: .interactive)
            controller.show(range: (start + 0.5)...(start + 5.5), playhead: start + 0.5, precision: .interactive)
            controller.settle()
        }
        // Complete everything still pending, in issue order; only the last exact request may count as shown.
        while engine.pendingSeekCount > 0 { engine.completeSeek() }
        XCTAssertEqual(engine.seeks.last!.seconds, 13, accuracy: 1.0 / 600, "the last release's exact frame")
        XCTAssertEqual(lastTolerance.before, 0)
        XCTAssertEqual(lastTolerance.after, 0)
        let seeks = engine.seeks.count
        controller.play()
        XCTAssertEqual(engine.seeks.count, seeks, "no extra seek: the exact start is on screen")
        XCTAssertEqual(engine.playCount, 1)
    }

    func testPlayRightAfterADragDoesNotWaitForTheDragSeekAndStartsAfterTheExactFrame() {
        loaded()
        controller.show(range: 11...16, playhead: 11, precision: .interactive)
        controller.play()
        XCTAssertEqual(engine.seeks.count, 3, "the exact start is requested at once")
        XCTAssertEqual(lastTolerance.after, 0)
        engine.completeSeek(finished: false)            // cancelled drag seek
        XCTAssertEqual(engine.playCount, 0, "a cancelled drag seek never starts playback")
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, 1, "playback starts on the exact frame")
    }

    func testAnExactSeekInFlightIsNotInterrupted() {
        loaded()
        controller.show(range: 12...17, playhead: 12, precision: .exact)
        XCTAssertEqual(engine.pendingSeekCount, 1)
        controller.show(range: 14...19, playhead: 14, precision: .exact)
        XCTAssertEqual(engine.seeks.count, 2, "the next exact request waits for the exact seek in flight")
        controller.show(range: 15...20, playhead: 15, precision: .interactive)
        XCTAssertEqual(engine.seeks.count, 2, "a drag request waits too")
        engine.completeSeek()
        XCTAssertEqual(engine.seeks.count, 3)
        XCTAssertEqual(engine.seeks.last!.seconds, 15, accuracy: 1.0 / 600, "only the latest request is issued next")
    }

    func testStaleDragSeekFromThePreviousSourceDoesNotAffectTheNewSource() {
        loaded()
        controller.show(range: 12...17, playhead: 12, precision: .interactive)
        controller.load(second, range: 0...5, playhead: 0)
        controller.play()
        engine.completeSeek(finished: false)            // the first source's drag seek
        XCTAssertEqual(engine.playCount, 0)
        engine.completeSeek()
        XCTAssertEqual(engine.playCount, 1)
    }
}
