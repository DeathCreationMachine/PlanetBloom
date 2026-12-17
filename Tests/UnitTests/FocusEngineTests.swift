import XCTest
#if canImport(PlanetBloomCore)
@testable import PlanetBloomCore
#else
@testable import PlanetBloom
#endif

final class FocusEngineTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testPlanSplitsFocusEvenlyWithBreaks() {
        let plan = SessionPlan(focusMinutes: 120, breaks: 2, breakMinutes: 10)
        XCTAssertEqual(plan.segments.map(\.kind), [.focus, .rest, .focus, .rest, .focus])
        XCTAssertEqual(plan.segments.filter { $0.kind == .focus }.map(\.seconds).reduce(0, +), 7200)
        XCTAssertEqual(plan.segments[1].seconds, 600)
    }

    func testSuggestedBreaksAllowMoreThanTwoOnLongSessions() {
        XCTAssertEqual(SessionPlan.suggestedBreaks(forFocusMinutes: 25), 0)
        XCTAssertEqual(SessionPlan.suggestedBreaks(forFocusMinutes: 60), 1)
        XCTAssertEqual(SessionPlan.suggestedBreaks(forFocusMinutes: 180), 3)
        XCTAssertEqual(SessionPlan.suggestedBreaks(forFocusMinutes: 240), 4)
    }

    func testPlanClampsInput() {
        let plan = SessionPlan(focusMinutes: 1000, breaks: 99, breakMinutes: 0)
        XCTAssertEqual(plan.focusMinutes, 240)
        XCTAssertEqual(plan.breaks, 6)
        XCTAssertEqual(plan.breakMinutes, 3)
    }

    func testRunsToCompletionAcrossSegmentsInOneJump() {
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 50, breaks: 1, breakMinutes: 5), start: t0)
        e.advance(to: t0.addingTimeInterval(10 * 60), adhans: [])
        XCTAssertEqual(e.remaining(at: t0.addingTimeInterval(10 * 60)), 15 * 60, accuracy: 0.001)
        // App suspended for an hour: replay everything.
        e.advance(to: t0.addingTimeInterval(3600), adhans: [])
        XCTAssertTrue(e.isFinished)
        XCTAssertFalse(e.endedEarly)
        XCTAssertEqual(e.focusedSeconds, 3000, accuracy: 0.001)
    }

    func testAdhanPausesFocusAndPrayerTimeIsNotCounted() {
        let adhan = AdhanEvent(prayer: .asr, time: t0.addingTimeInterval(10 * 60))
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 30, breaks: 0, breakMinutes: 5), start: t0, prayerPauseSeconds: 15 * 60)
        e.advance(to: t0.addingTimeInterval(12 * 60), adhans: [adhan])
        XCTAssertEqual(e.phase, .prayer(.asr, since: adhan.time))
        XCTAssertEqual(e.focusedSeconds, 600, accuracy: 0.001)
        XCTAssertEqual(e.remaining(at: t0.addingTimeInterval(12 * 60)), 20 * 60, accuracy: 0.001)
        // Auto-resume after 15 minutes of prayer, then 20 more minutes of focus.
        e.advance(to: t0.addingTimeInterval(25 * 60 + 1), adhans: [adhan])
        XCTAssertEqual(e.phase, .running)
        e.advance(to: t0.addingTimeInterval(45 * 60), adhans: [adhan])
        XCTAssertTrue(e.isFinished)
        XCTAssertEqual(e.focusedSeconds, 1800, accuracy: 0.001)
        XCTAssertEqual(e.prayerPauses, 1)
    }

    func testAdhanDuringBreakDoesNotEatTheBreak() {
        // focus 0-25, rest 25-30, focus 30-55. Adhan at minute 27, during the break.
        let adhan = AdhanEvent(prayer: .maghrib, time: t0.addingTimeInterval(27 * 60))
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 50, breaks: 1, breakMinutes: 5), start: t0, prayerPauseSeconds: nil)
        e.advance(to: t0.addingTimeInterval(40 * 60), adhans: [adhan])
        XCTAssertEqual(e.phase, .prayer(.maghrib, since: adhan.time))
        XCTAssertEqual(e.currentSegment?.kind, .rest)
        XCTAssertEqual(e.remaining(at: t0.addingTimeInterval(40 * 60)), 3 * 60, accuracy: 0.001)
        // Manual resume ("done praying") at minute 45: three minutes of break left.
        e.resume(at: t0.addingTimeInterval(45 * 60))
        e.advance(to: t0.addingTimeInterval(48 * 60), adhans: [adhan])
        XCTAssertEqual(e.currentSegment?.kind, .focus)
    }

    func testAutoPauseOffIgnoresAdhan() {
        let adhan = AdhanEvent(prayer: .dhuhr, time: t0.addingTimeInterval(5 * 60))
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 10, breaks: 0, breakMinutes: 5), start: t0, autoPauseForPrayer: false)
        e.advance(to: t0.addingTimeInterval(11 * 60), adhans: [adhan])
        XCTAssertTrue(e.isFinished)
    }

    func testManualPauseFreezesTime() {
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 25, breaks: 0, breakMinutes: 5), start: t0)
        e.pause(at: t0.addingTimeInterval(300), adhans: [])
        e.advance(to: t0.addingTimeInterval(3000), adhans: [])
        XCTAssertEqual(e.phase, .paused)
        XCTAssertEqual(e.remaining(at: t0.addingTimeInterval(3000)), 20 * 60, accuracy: 0.001)
        e.resume(at: t0.addingTimeInterval(3000))
        e.advance(to: t0.addingTimeInterval(3000 + 1200), adhans: [])
        XCTAssertTrue(e.isFinished)
    }

    func testSkipBreakAndStopEarly() {
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 50, breaks: 1, breakMinutes: 10), start: t0)
        e.advance(to: t0.addingTimeInterval(26 * 60), adhans: [])
        XCTAssertEqual(e.currentSegment?.kind, .rest)
        e.skipBreak(at: t0.addingTimeInterval(26 * 60), adhans: [])
        XCTAssertEqual(e.currentSegment?.kind, .focus)
        XCTAssertEqual(e.focusBlockNumber, 2)
        XCTAssertTrue(e.stop(at: t0.addingTimeInterval(30 * 60), adhans: []))
        XCTAssertTrue(e.endedEarly)
        XCTAssertEqual(e.focusedSeconds, 29 * 60, accuracy: 0.001)
    }

    func testNextStopPrefersAdhanAndProjectsTimeline() {
        let adhan = AdhanEvent(prayer: .isha, time: t0.addingTimeInterval(20 * 60))
        let e = FocusEngine(plan: SessionPlan(focusMinutes: 60, breaks: 1, breakMinutes: 5), start: t0, prayerPauseSeconds: 10 * 60)
        let stop = e.nextStop(adhans: [adhan])
        XCTAssertEqual(stop?.reason, .adhan)
        XCTAssertEqual(stop?.prayer, .isha)
        let stops = e.projectedStops(adhans: [adhan])
        XCTAssertEqual(stops.map(\.reason), [.adhan, .prayerOver, .segmentEnd, .segmentEnd, .segmentEnd])
        XCTAssertNil(stops.last?.next)
    }

    func testEngineRoundTripsThroughCodable() throws {
        var e = FocusEngine(plan: SessionPlan(focusMinutes: 25, breaks: 0, breakMinutes: 5), start: t0)
        e.advance(to: t0.addingTimeInterval(61), adhans: [])
        let data = try JSONEncoder().encode(e)
        XCTAssertEqual(try JSONDecoder().decode(FocusEngine.self, from: data), e)
    }
}
