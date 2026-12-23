import XCTest
@testable import Mellow

/// ADR-058 range step rules: duration policy (below 1 s rejected, 1–5 s whole, above 5 s needs a range, no upper
/// source cap), the draft rules (shift / stretch / centre), navigation (`다음` / `이전` / `건너뛰기` / `취소`), the exact
/// conversion and how a confirmed outcome reshapes the Accepted Set (selection order, skipped dropped).
@MainActor
final class ImportRangeSelectionSessionTests: XCTestCase {
    actor Inspector: ImportSourceInspecting {
        private var facts: [URL: ImportSourceFacts] = [:]
        func set(_ value: ImportSourceFacts, for url: URL) { facts[url] = value }
        func inspect(url: URL) async throws -> ImportSourceFacts {
            guard let value = facts[url] else { throw ImportInspectionError.sourceMissing }
            return value
        }
    }

    private func time(_ value: Int64, _ timescale: Int32) -> MediaTime { try! MediaTime(value: value, timescale: timescale) }

    private func facts(_ duration: MediaTime, audio: Bool = true) -> ImportSourceFacts {
        ImportSourceFacts(
            duration: .exact(duration), isReadable: true, isPlayable: true, isExportable: true, hasProtectedContent: false,
            hasVideoTrack: true, hasAudioTrack: audio, container: .quickTime, videoCodec: .h264(fourCC: "avc1"),
            naturalWidth: 1080, naturalHeight: 1920, preferredTransform: .identity,
            nominalFrameRate: 30, minimumFrameDuration: nil, bitsPerComponent: 8, highBitDepthProfile: .no,
            fullRangeVideo: .no, colorPrimaries: .rec709, transferFunction: .rec709, ycbcrMatrix: .rec709,
            hasDolbyVisionConfiguration: false, ancillaryHDRMetadata: [],
            aperture: .classify(encodedWidth: 1080, encodedHeight: 1920, cleanAperture: nil, pixelAspectRatio: nil),
            audio: audio ? ImportAudioFacts(fourCC: "aac ", sampleRate: 48_000, channelCount: 2) : nil,
            byteCount: 4_000_000, modificationDate: Date(timeIntervalSince1970: 1_000))
    }

    private func preflight(_ durations: [MediaTime]) async throws -> (ImportSelectionPreflightOutcome, [ImportCandidate]) {
        let inspector = Inspector()
        var candidates: [ImportCandidate] = []
        for (index, duration) in durations.enumerated() {
            let url = URL(fileURLWithPath: "/workspace/range-\(index).mov")
            await inspector.set(facts(duration), for: url)
            candidates.append(ImportCandidate(url: url))
        }
        let outcome = try await ImportSelectionPreflight(inspector: inspector).run(candidates, context: candidates.count == 1 ? .singleCandidate : .multipleItems)
        return (outcome, candidates)
    }

    // MARK: - Duration policy

    func testDurationPolicy() async throws {
        let (outcome, _) = try await preflight([time(599, 600), .seconds(1), .seconds(5), time(3001, 600), time(3120, 600),
                                                time(52_001, 10_000), .seconds(30), .seconds(3_600)])
        XCTAssertEqual(outcome.excluded.map(\.rejection), [.durationBelowMinimum], "only below 1.0 s is rejected")
        XCTAssertEqual(outcome.accepted.map(\.requiresRangeSelection), [false, false, false, false, true, true, true],
                       "1 s, 5.0 s, 5.0 s + 1 tick and exactly 5.2 s are whole; above 5.2 s needs a range, no cap")
        XCTAssertEqual(outcome.rangeSelectionItems.count, 3)
        for item in outcome.rangeSelectionItems {
            XCTAssertEqual(item.preparationPath.normalization?.reasons.last, .segment, "segment is always the last reason")
            XCTAssertNil(item.segment)
            XCTAssertThrowsError(try WorkingMediaPlanBuilder.plan(for: item), "no plan (and no attempt) without a range")
        }
        // Whole-video items keep the fast path / plan exactly as before.
        XCTAssertEqual(outcome.accepted[0].preparationPath, .fastPathCopy)
        XCTAssertNil(outcome.accepted[0].segment)
        XCTAssertEqual(outcome.notice, .shortItemsExcluded)
    }

    func testSegmentBounds() throws {
        let source = MediaTime.seconds(30)
        XCTAssertNoThrow(try ImportSourceSegment(start: .zero, duration: .seconds(1), within: source))
        XCTAssertNoThrow(try ImportSourceSegment(start: .seconds(25), duration: .seconds(5), within: source))
        XCTAssertThrowsError(try ImportSourceSegment(start: time(-1, 600), duration: .seconds(2), within: source))
        XCTAssertThrowsError(try ImportSourceSegment(start: .zero, duration: time(599, 600), within: source))
        XCTAssertThrowsError(try ImportSourceSegment(start: .zero, duration: time(3001, 600), within: source))
        XCTAssertThrowsError(try ImportSourceSegment(start: time(15001, 600), duration: .seconds(5), within: source))
    }

    func testSelectingKeepsWholeSourceAndMakesClipTheRange() async throws {
        let (outcome, _) = try await preflight([.seconds(30)])
        let item = try XCTUnwrap(outcome.rangeSelectionItems.first)
        let chosen = try item.selecting(try ImportSourceSegment(start: .seconds(12), duration: .seconds(5), within: .seconds(30)))
        XCTAssertFalse(chosen.requiresRangeSelection)
        XCTAssertTrue(chosen.sourceDuration.isSameTime(as: .seconds(5)), "the Clip's duration is the range's")
        XCTAssertTrue(chosen.fullSourceDuration.isSameTime(as: .seconds(30)))
        let plan = try WorkingMediaPlanBuilder.plan(for: chosen)
        XCTAssertEqual(plan.segmentStart, .seconds(12))
        XCTAssertTrue(plan.sourceDuration.isSameTime(as: .seconds(5)))
        XCTAssertTrue(plan.acceptedOutputDuration.contains(.seconds(5)))
        guard case .transcode = plan.audio else { return XCTFail("a range's AAC is re-encoded for a sample-accurate cut") }
        // Re-selecting from the selected item works against the whole source, never the previous range.
        let again = try chosen.selecting(try ImportSourceSegment(start: .seconds(25), duration: .seconds(5), within: .seconds(30)))
        XCTAssertEqual(again.segment?.start, .seconds(25))
        // A whole-video item takes no range.
        let (short, _) = try await preflight([.seconds(4)])
        XCTAssertThrowsError(try short.accepted[0].selecting(try ImportSourceSegment(start: .zero, duration: .seconds(2), within: .seconds(4))))
    }

    // MARK: - Draft rules

    private func session(_ durations: [MediaTime], allowsSkip: Bool = true) async throws -> ImportRangeSelectionSession {
        let (outcome, _) = try await preflight(durations)
        return ImportRangeSelectionSession(items: outcome.rangeSelectionItems, allowsSkip: allowsSkip)
    }

    func testInitialDraftIsFirstFiveSeconds() async throws {
        let s = try await session([.seconds(30)])
        XCTAssertEqual(s.draft, .init(start: 0, end: 5, playhead: 0))
        XCTAssertNil(s.outcome)
    }

    func testShiftKeepsLengthInsideSource() async throws {
        let s = try await session([.seconds(30)])
        s.shift(toStart: 12)
        XCTAssertEqual(s.draft, .init(start: 12, end: 17, playhead: 12))
        s.shift(toStart: 40)
        XCTAssertEqual(s.draft.start, 25)
        XCTAssertEqual(s.draft.end, 30)
        s.shift(toStart: -3)
        XCTAssertEqual(s.draft.start, 0)
        XCTAssertEqual(s.draft.duration, 5, accuracy: 1e-9)
    }

    func testStretchLimits() async throws {
        let s = try await session([.seconds(30)])
        s.shift(toStart: 10)                       // 10–15
        s.stretch(.start, to: 14.5)
        XCTAssertEqual(s.draft.start, 14, "at least 1 s")
        s.stretch(.start, to: 2)
        XCTAssertEqual(s.draft.start, 10, "at most 5 s")
        s.stretch(.end, to: 10.2)
        XCTAssertEqual(s.draft.end, 11, "end ≥ start + 1")
        XCTAssertEqual(s.draft.playhead, 11 - ImportRangeSelectionSession.endFrameOffset, accuracy: 1e-9, "shows the last frame before the end")
        s.stretch(.end, to: 99)
        XCTAssertEqual(s.draft.end, 15, "end ≤ start + 5")
        s.shift(toStart: 27)                       // 25–30
        s.stretch(.end, to: 31)
        XCTAssertEqual(s.draft.end, 30, "never beyond the source")
        s.stretch(.start, to: 27.37)
        XCTAssertEqual(s.draft.start, 27.37, accuracy: 1e-9, "fractional seconds")
        XCTAssertEqual(s.draft.duration, 2.63, accuracy: 1e-9)
    }

    func testOverviewCentres() async throws {
        let s = try await session([.seconds(126)])
        s.center(at: 60)
        XCTAssertEqual(s.draft.start, 57.5)
        s.center(at: 126)
        XCTAssertEqual(s.draft.end, 126)
        s.center(at: 0)
        XCTAssertEqual(s.draft.start, 0)
    }

    // MARK: - Exact conversion

    func testSegmentConversionIsExactAndBounded() {
        let source = time(30_030, 1000)    // 30.03 s
        let middle = ImportRangeSelectionSession.segment(start: 12.0004, end: 17.0004, in: source)
        XCTAssertEqual(middle?.start, time(7200, 600))
        XCTAssertTrue(middle?.duration.isSameTime(as: .seconds(5)) ?? false)
        // Ending at the source end: the range ends exactly there (no rounding past or short of it).
        let terminal = ImportRangeSelectionSession.segment(start: 25.03, end: 30.03, in: source)
        XCTAssertTrue(terminal.map { ($0.start + $0.duration).isSameTime(as: source) } ?? false)
        // Length never leaves 1–5 s through rounding.
        let tiny = ImportRangeSelectionSession.segment(start: 3.0, end: 3.9996, in: source)
        XCTAssertTrue(tiny?.duration.isSameTime(as: .seconds(1)) ?? false)
        let fractional = ImportRangeSelectionSession.segment(start: 4.321, end: 8.021, in: source)
        XCTAssertEqual(fractional?.start, time(2593, 600))
        XCTAssertEqual(fractional?.duration, time(2220, 600))
    }

    // MARK: - Navigation and outcome

    func testMixedBatchKeepsSelectionOrderAndAsksOnlyLongItems() async throws {
        let (outcome, candidates) = try await preflight([.seconds(30), .seconds(4), .seconds(126)])
        XCTAssertEqual(outcome.rangeSelectionItems.map(\.candidate), [candidates[0], candidates[2]], "the 4 s item is never asked about")
        let s = ImportRangeSelectionSession(items: outcome.rangeSelectionItems, allowsSkip: true)
        XCTAssertEqual(s.count, 2)
        XCTAssertFalse(s.isLast)
        XCTAssertFalse(s.canGoBack)
        s.shift(toStart: 12)
        s.confirmCurrent()
        XCTAssertEqual(s.index, 1)
        XCTAssertTrue(s.isLast)
        XCTAssertEqual(s.draft.start, 0, "the next long source starts at its first 5 s")
        s.center(at: 123.5)
        XCTAssertEqual(s.draft.start, 121)
        s.confirmCurrent()
        let result = await s.result()
        let resolved = try XCTUnwrap(ImportRangeResolution.apply(result, to: outcome.accepted))
        XCTAssertEqual(resolved.kept.map(\.candidate), candidates, "3 clips in picker order")
        XCTAssertTrue(resolved.dropped.isEmpty)
        XCTAssertEqual(resolved.kept.map(\.segment?.start), [.some(time(7200, 600)), nil, .some(time(72_600, 600))])
        let total = resolved.kept.reduce(MediaTime.zero) { $0 + $1.sourceDuration }
        XCTAssertTrue(total.isSameTime(as: .seconds(14)), "5 + 4 + 5 = 14 s")
        // Every kept item is plannable / fast-path; the long ones cover only their range.
        for item in resolved.kept where item.preparationPath.normalization != nil {
            XCTAssertTrue(try WorkingMediaPlanBuilder.plan(for: item).sourceDuration.isSameTime(as: .seconds(5)))
        }
    }

    func testBackKeepsDraftsAndSkipDropsItem() async throws {
        let (outcome, candidates) = try await preflight([.seconds(30), .seconds(4), .seconds(126)])
        let s = ImportRangeSelectionSession(items: outcome.rangeSelectionItems, allowsSkip: true)
        s.shift(toStart: 7)
        s.confirmCurrent()
        s.shift(toStart: 50)
        s.goBack()
        XCTAssertEqual(s.index, 0)
        XCTAssertEqual(s.draft.start, 7, "the earlier draft is kept")
        s.confirmCurrent()
        XCTAssertEqual(s.draft.start, 50, "and so is the later one")
        s.skipCurrent()
        let final = await s.result()
        let resolved = try XCTUnwrap(ImportRangeResolution.apply(final, to: outcome.accepted))
        XCTAssertEqual(resolved.kept.map(\.candidate), [candidates[0], candidates[1]])
        XCTAssertEqual(resolved.dropped.map(\.candidate), [candidates[2]])
    }

    func testSkipThenBackUnskips() async throws {
        let s = try await session([.seconds(30), .seconds(40)])
        s.skipCurrent()
        s.goBack()
        s.confirmCurrent()
        s.confirmCurrent()
        guard case .confirmed(let ranges) = await s.result() else { return XCTFail() }
        XCTAssertEqual(ranges.count, 2)
    }

    func testSkippingEverythingLeavesNothing() async throws {
        let (outcome, _) = try await preflight([.seconds(30), .seconds(40)])
        let s = ImportRangeSelectionSession(items: outcome.rangeSelectionItems, allowsSkip: true)
        s.skipCurrent()
        s.skipCurrent()
        let final = await s.result()
        let resolved = try XCTUnwrap(ImportRangeResolution.apply(final, to: outcome.accepted))
        XCTAssertTrue(resolved.kept.isEmpty, "nothing remains: the caller makes no change")
        XCTAssertEqual(resolved.dropped.count, 2)
    }

    func testSkipUnavailableForSingleVideo() async throws {
        let s = try await session([.seconds(30)], allowsSkip: false)
        s.skipCurrent()
        XCTAssertNil(s.outcome)
        XCTAssertEqual(s.index, 0)
    }

    func testCancelDropsWholeBatchAndIsFinal() async throws {
        let (outcome, _) = try await preflight([.seconds(30), .seconds(4), .seconds(126)])
        let s = ImportRangeSelectionSession(items: outcome.rangeSelectionItems, allowsSkip: true)
        s.confirmCurrent()
        s.cancel()
        let final = await s.result()
        XCTAssertEqual(final, .cancelled)
        XCTAssertNil(ImportRangeResolution.apply(.cancelled, to: outcome.accepted), "no partial append")
        // Nothing changes after the outcome.
        s.confirmCurrent()
        s.shift(toStart: 3)
        XCTAssertEqual(s.outcome, .cancelled)
        XCTAssertEqual(s.draft.start, 0)
    }

    func testResultWaitsForTheUser() async throws {
        let s = try await session([.seconds(30)])
        let waiter = Task { await s.result() }
        await Task.yield()
        s.shift(toStart: 2.5)
        s.confirmCurrent()
        guard case .confirmed(let ranges) = await waiter.value else { return XCTFail() }
        XCTAssertEqual(ranges.first?.value.start, time(1500, 600))
    }
}
