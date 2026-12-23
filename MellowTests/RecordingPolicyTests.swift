import XCTest
@testable import Mellow

final class RecordingPolicyTests: XCTestCase {
    func testStrictOneSecondLowerBound() {
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.97, selectedMaximum: 3), .tooShort, "no rounding up")
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.999, selectedMaximum: 3), .tooShort)
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.0, selectedMaximum: 3), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.4, selectedMaximum: 3), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 0, selectedMaximum: 3), .tooShort)
        XCTAssertEqual(RecordingPolicy.judge(duration: .nan, selectedMaximum: 3), .tooShort)
    }

    func testOneFrameUpperToleranceOnly() {
        let frame = RecordingPolicy.upperDurationTolerance
        XCTAssertEqual(frame, 1.0 / 30.0, accuracy: 1e-9)
        XCTAssertEqual(RecordingPolicy.judge(duration: 3.0, selectedMaximum: 3), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 3.0 + frame * 0.9, selectedMaximum: 3), .valid, "encoder quantization absorbed")
        XCTAssertEqual(RecordingPolicy.judge(duration: 3.0 + frame * 1.5, selectedMaximum: 3), .tooLong)
        XCTAssertEqual(RecordingPolicy.judge(duration: 2.2, selectedMaximum: 5), .valid, "interruption at 2.2s under a 5s preset")
    }

    func testEveryPresetIsAMaximumCappedAtTheClipCeiling() {
        for preset in CameraDuration.allCases where preset != .one && preset != .five {
            let max = TimeInterval(preset.rawValue)
            XCTAssertEqual(RecordingPolicy.judge(duration: max, selectedMaximum: max), .valid, "\(preset)")
            XCTAssertEqual(RecordingPolicy.judge(duration: max + 0.2, selectedMaximum: max), .tooLong, "\(preset)")
        }
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.2001, selectedMaximum: 9), .tooLong, "absolute cap is the 5.2 s clip ceiling")
        XCTAssertEqual(RecordingPolicy.absoluteMaximumDuration, 5)
        XCTAssertEqual(CameraDuration.three.rawValue, 3, "default preset")
    }

    func testOneSecondPresetRecordsToTwelveTenthsAndAcceptsOneToTwelveTenthsInclusive() {
        XCTAssertEqual(RecordingPolicy.recordingCap(selectedMaximum: 1), 1.2)
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.999, selectedMaximum: 1), .tooShort, "strict 1.0 s minimum kept")
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.915, selectedMaximum: 1), .tooShort, "measured device result under the old 1.0 s cap")
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.0, selectedMaximum: 1), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.1, selectedMaximum: 1), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.2, selectedMaximum: 1), .valid, "1.2 s inclusive")
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.2001, selectedMaximum: 1), .tooLong)
    }

    func testTwoToFourSecondPresetsAreUnchanged() {
        for seconds in 2...4 {
            let max = TimeInterval(seconds)
            XCTAssertEqual(RecordingPolicy.recordingCap(selectedMaximum: max), max, "cap = preset for \(seconds) s")
            XCTAssertEqual(RecordingPolicy.judge(duration: max + RecordingPolicy.upperDurationTolerance, selectedMaximum: max), .valid)
            XCTAssertEqual(RecordingPolicy.judge(duration: max + RecordingPolicy.upperDurationTolerance * 1.5, selectedMaximum: max), .tooLong)
        }
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.2, selectedMaximum: 2), .valid, "no new tolerance outside the 1 s preset")
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.97, selectedMaximum: 5), .tooShort, "manual early stop below 1.0 s still discarded")
    }

    /// ADR-029 / ADR-033 amendment (2026-12-23): the 5 s preset records with a 5.1 s cap and accepts 1.0–5.2 s inclusive.
    func testFiveSecondPresetRecordsToFivePointOneAndAcceptsUpToTheClipCeiling() {
        XCTAssertEqual(RecordingPolicy.recordingCap(selectedMaximum: 5), 5.1)
        XCTAssertEqual(RecordingPolicy.clipMaximumDuration, 5.2, accuracy: 1e-12)
        XCTAssertEqual(RecordingPolicy.judge(duration: 0.999, selectedMaximum: 5), .tooShort)
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.0, selectedMaximum: 5), .valid, "manual early stop at 1.0 s kept")
        XCTAssertEqual(RecordingPolicy.judge(duration: 1.565, selectedMaximum: 5), .valid, "measured manual stop")
        XCTAssertEqual(RecordingPolicy.judge(duration: 4.99, selectedMaximum: 5), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.0, selectedMaximum: 5), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.0317, selectedMaximum: 5), .valid, "measured iPhone 12 rear result")
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.1, selectedMaximum: 5), .valid)
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.2, selectedMaximum: 5), .valid, "5.2 s inclusive")
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.2001, selectedMaximum: 5), .tooLong)
        XCTAssertEqual(RecordingPolicy.judge(duration: 5.2001, selectedMaximum: RecordingPolicy.absoluteMaximumDuration), .tooLong, "recovery uses the same ceiling")
    }

    func testStorageGateIs200MB() {
        XCTAssertEqual(RecordingPolicy.minimumUsableStorageBytes, 200 * 1_024 * 1_024)
        XCTAssertFalse(RecordingPolicy.hasSufficientStorage(usableBytes: 199 * 1_024 * 1_024))
        XCTAssertTrue(RecordingPolicy.hasSufficientStorage(usableBytes: 200 * 1_024 * 1_024))
    }

    func testOneSharedClipCeilingOfFivePointTwoSeconds() {
        XCTAssertTrue(ClipPolicy.maximumDuration.isSameTime(as: try! MediaTime(value: 52, timescale: 10)))
        XCTAssertEqual(ImportPreflightPolicy.maximumDuration, ClipPolicy.maximumDuration, "whole-video import uses the clip ceiling")
        XCTAssertEqual(RecordingPolicy.clipMaximumDuration, ClipPolicy.maximumDuration.seconds, "camera uses the clip ceiling")
        XCTAssertTrue(ImportPreflightPolicy.rangeSelectionMaximumDuration.isSameTime(as: .seconds(5)), "range selection stays 1.0–5.0 s")
        XCTAssertEqual(ImportRangeSelectionSession.maximumSeconds, 5.0)
    }
}
