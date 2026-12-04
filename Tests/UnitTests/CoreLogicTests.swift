import XCTest
#if canImport(AnmiCore)
@testable import AnmiCore
#else
@testable import AnmiAqlak
#endif

final class CoreLogicTests: XCTestCase {
    var riyadhCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        c.firstWeekday = 1
        return c
    }

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        riyadhCalendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Prayer times

    func testUmmAlQuraRiyadhTimesAreInOrderAndPlausible() {
        let adhans = PrayerSchedule.adhans(on: date(2026, 12, 4), at: SaudiCity.city(id: "riyadh").location)
        XCTAssertEqual(adhans.map(\.prayer), [.fajr, .dhuhr, .asr, .maghrib, .isha])
        XCTAssertEqual(adhans.map(\.time), adhans.map(\.time).sorted())
        let hm = adhans.map { riyadhCalendar.dateComponents([.hour, .minute], from: $0.time) }
        // Early December in Riyadh: Fajr about 05:0x, Dhuhr about 11:4x, Maghrib about 17:0x.
        XCTAssertEqual(hm[0].hour, 5)
        XCTAssertEqual(hm[1].hour, 11)
        XCTAssertEqual(hm[3].hour, 17)
        // Umm al-Qura: Isha is 90 minutes after Maghrib (120 in Ramadan).
        XCTAssertEqual(adhans[4].time.timeIntervalSince(adhans[3].time), 90 * 60, accuracy: 60)
        let ramadan = PrayerSchedule.adhans(on: date(2026, 12, 4), at: SaudiCity.city(id: "riyadh").location, ramadanIsha: true)
        XCTAssertEqual(ramadan[4].time.timeIntervalSince(ramadan[3].time), 120 * 60, accuracy: 60)
    }

    func testAdhansAroundCoverSeveralDaysAndNextWorks() {
        let now = date(2026, 12, 4, 23, 0)
        let all = PrayerSchedule.adhans(around: now, at: SaudiCity.city(id: "jeddah").location)
        XCTAssertEqual(all.count, 20)
        XCTAssertEqual(PrayerSchedule.next(after: now, in: all)?.prayer, .fajr)
    }

    func testLocationIsCoarsened() {
        let l = PrayerLocation(latitude: 24.713612, longitude: 46.675297).coarse
        XCTAssertEqual(l.latitude, 24.71, accuracy: 0.0001)
        XCTAssertEqual(l.longitude, 46.68, accuracy: 0.0001)
    }

    func testEveryCityHasUniqueIDAndArabicName() {
        XCTAssertEqual(Set(SaudiCity.all.map(\.id)).count, SaudiCity.all.count)
        XCTAssertTrue(SaudiCity.all.allSatisfy { !$0.nameAR.isEmpty && !$0.nameEN.isEmpty })
        XCTAssertEqual(SaudiCity.city(id: "nope").id, "riyadh")
    }

    // MARK: SM-2

    func testSM2Progression() {
        var s = SM2State()
        s = SM2.review(s, grade: .good)
        XCTAssertEqual(s.intervalDays, 1)
        s = SM2.review(s, grade: .good)
        XCTAssertEqual(s.intervalDays, 6)
        s = SM2.review(s, grade: .easy)
        XCTAssertGreaterThan(s.intervalDays, 14)
        XCTAssertGreaterThan(s.ease, 2.5)
        let failed = SM2.review(s, grade: .again)
        XCTAssertEqual(failed.repetitions, 0)
        XCTAssertEqual(failed.intervalDays, 0)
        XCTAssertLessThan(failed.ease, s.ease)
    }

    func testSM2EaseNeverDropsBelowFloor() {
        var s = SM2State()
        for _ in 0..<20 { s = SM2.review(s, grade: .again) }
        XCTAssertEqual(s.ease, SM2.minimumEase, accuracy: 0.0001)
    }

    func testSM2DueDate() {
        let now = date(2026, 12, 4, 15)
        XCTAssertEqual(SM2.dueDate(for: SM2State(intervalDays: 0), reviewedAt: now, calendar: riyadhCalendar), now)
        XCTAssertEqual(SM2.dueDate(for: SM2State(intervalDays: 6), reviewedAt: now, calendar: riyadhCalendar), date(2026, 12, 10, 0))
    }

    // MARK: Stats

    func testStatsTodayWeekAndStreak() {
        let math = UUID()
        let now = date(2026, 12, 4, 20)  // Friday
        let records = [
            SessionRecord(subjectID: math, endedAt: date(2026, 12, 4, 9), focusSeconds: 1500, completed: true),
            SessionRecord(subjectID: nil, endedAt: date(2026, 12, 3, 9), focusSeconds: 3000, completed: true),
            SessionRecord(subjectID: math, endedAt: date(2026, 12, 2, 9), focusSeconds: 600, completed: false),
            SessionRecord(subjectID: math, endedAt: date(2026, 11, 29, 9), focusSeconds: 600, completed: true)
        ]
        XCTAssertEqual(StudyStats.seconds(onDay: DayKey.key(for: now, calendar: riyadhCalendar), records, calendar: riyadhCalendar), 1500)
        XCTAssertEqual(StudyStats.streak(now: now, records, calendar: riyadhCalendar), 3)
        // Week starts Sunday 29 Nov.
        XCTAssertEqual(StudyStats.weekSeconds(now: now, records, calendar: riyadhCalendar), 5700)
        let days = StudyStats.lastDays(7, endingAt: now, records, calendar: riyadhCalendar)
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(days.last?.seconds, 1500)
        // Streak still counts from yesterday if today is empty.
        XCTAssertEqual(StudyStats.streak(now: date(2026, 12, 5, 8), records, calendar: riyadhCalendar), 3)
    }

    func testDayKeyRoundTrip() {
        let key = DayKey.key(for: date(2026, 12, 31), calendar: riyadhCalendar)
        XCTAssertEqual(key, 20261231)
        XCTAssertEqual(DayKey.adding(days: 1, to: key, calendar: riyadhCalendar), 20270101)
    }

    // MARK: Mind map

    func testMindMapOnlyLightsCompletedSessionsAndStaysInBounds() {
        let a = UUID(), b = UUID()
        var records: [SessionRecord] = []
        for i in 0..<120 {
            records.append(SessionRecord(subjectID: i % 3 == 0 ? b : a, endedAt: Date(timeIntervalSince1970: Double(i) * 4000), focusSeconds: 1500, completed: i % 10 != 0))
        }
        let map = MindMapLayout.build(subjects: [a, b], sessions: records)
        XCTAssertEqual(map.stars.count, 108)
        XCTAssertEqual(map.clusters.count, 2)
        XCTAssertTrue(map.stars.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        XCTAssertTrue(map.links.allSatisfy { $0.from < map.stars.count && $0.to < map.stars.count })
        XCTAssertEqual(map.totalHours, 45, accuracy: 0.001)
        XCTAssertEqual(map.level, 10)
        // Deterministic.
        XCTAssertEqual(MindMapLayout.build(subjects: [a, b], sessions: records), map)
    }

    func testMindMapEmptyAndLevels() {
        let map = MindMapLayout.build(subjects: [], sessions: [])
        XCTAssertTrue(map.stars.isEmpty)
        XCTAssertEqual(map.level, 1)
        XCTAssertEqual(MindMapLayout.level(forHours: 1).level, 2)
        XCTAssertEqual(MindMapLayout.level(forHours: 2).progress, 0.5, accuracy: 0.0001)
    }
}

final class OrderingTests: XCTestCase {
    func testBetween() {
        XCTAssertEqual(Ordering.between(1, 2), 1.5)
        XCTAssertEqual(Ordering.between(3, nil), 4)
        XCTAssertEqual(Ordering.between(nil, 3), 2)
        XCTAssertEqual(Ordering.between(nil, nil), 0)
    }

    func testMovedOrderKeepsSequenceSorted() {
        let orders: [Double] = [0, 1, 2, 3, 4]
        // Move first item to the end (SwiftUI passes destination = count).
        let a = Ordering.movedOrder(orders: orders, from: 0, to: 5)
        XCTAssertGreaterThan(a, 4)
        // Move last item to the top.
        XCTAssertLessThan(Ordering.movedOrder(orders: orders, from: 4, to: 0), 0)
        // Move item 1 between 3 and 4.
        let c = Ordering.movedOrder(orders: orders, from: 1, to: 4)
        XCTAssertTrue(c > 3 && c < 4)
        XCTAssertTrue(Ordering.needsRenumber([1, 1]))
        XCTAssertFalse(Ordering.needsRenumber(orders))
    }
}
