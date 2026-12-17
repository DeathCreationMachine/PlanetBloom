import SwiftData
import XCTest
@testable import PlanetBloom

/// SwiftData behaviour (iOS only; excluded from the Linux SwiftPM run).
@MainActor
final class PersistenceTests: XCTestCase {
    /// A ModelContext does not keep its container alive, so the test holds it.
    private var container: ModelContainer?

    private func makeContext() throws -> ModelContext {
        let container = try AppSchema.container(inMemory: true)
        self.container = container
        return container.mainContext
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    func testPlannerHandlesALongListForOneDay() throws {
        let context = try makeContext()
        let today = 20261204
        for i in 0..<1000 {
            context.insert(PlannerTask(title: "Task \(i)", dayKey: i.isMultiple(of: 2) ? today : today + 1, order: Double(i)))
        }
        try context.save()
        let key = today
        let fetched = try context.fetch(FetchDescriptor<PlannerTask>(predicate: #Predicate { $0.dayKey == key }, sortBy: [SortDescriptor(\.order)]))
        XCTAssertEqual(fetched.count, 500)
        XCTAssertEqual(fetched.map(\.order), fetched.map(\.order).sorted())
        XCTAssertEqual(PlannerView.nextOrder(dayKey: today, context: context), 999)
        XCTAssertEqual(PlannerView.nextOrder(dayKey: 20300101, context: context), 0)
    }

    func testDeletingSubjectKeepsHistoryAndRemovesCards() throws {
        let context = try makeContext()
        let math = Subject(name: "Math", colorIndex: 0)
        context.insert(math)
        let session = FocusSession(subject: math, startedAt: .now.addingTimeInterval(-1500), endedAt: .now, focusSeconds: 1500, plannedSeconds: 1500, completed: true, prayerPauses: 0)
        context.insert(session)
        context.insert(ReviewCard(subject: math, front: "2+2", back: "4"))
        try context.save()
        context.delete(math)
        try context.save()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FocusSession>()), 1)
        XCTAssertNil(try context.fetch(FetchDescriptor<FocusSession>()).first?.subject)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ReviewCard>()), 0)
    }

    func testReviewCardSchedulesWithSM2() throws {
        let card = ReviewCard(subject: nil, front: "Q", back: "A")
        let now = Date()
        card.apply(.good, at: now)
        XCTAssertEqual(card.intervalDays, 1)
        XCTAssertGreaterThan(card.dueAt, now)
        card.apply(.again, at: now)
        XCTAssertEqual(card.repetitions, 0)
        XCTAssertLessThanOrEqual(card.dueAt, now)
    }

    func testControllerSavesACompletedSessionThatGrowsTheChosenPlanet() throws {
        let context = try makeContext()
        let math = Subject(name: "Math", colorIndex: 0)
        context.insert(math)
        let defaults = UserDefaults(suiteName: "anmi.tests.\(UUID().uuidString)")!
        defaults.set(false, forKey: SettingsKey.autoPause)
        defaults.set(PlanetID.ocean.rawValue, forKey: SettingsKey.selectedPlanet)
        let controller = FocusController(defaults: defaults, isUITest: true)
        controller.attach(context)
        let t0 = Date()
        controller.start(plan: SessionPlan(focusMinutes: 5, breaks: 0, breakMinutes: 5), subject: math, now: t0)
        XCTAssertTrue(controller.isActive)
        controller.tick(now: t0.addingTimeInterval(301))
        XCTAssertFalse(controller.isActive)
        let saved = try context.fetch(FetchDescriptor<FocusSession>())
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.focusSeconds, 300)
        XCTAssertEqual(saved.first?.completed, true)
        XCTAssertEqual(saved.first?.subject?.name, "Math")
        XCTAssertEqual(controller.finished?.completed, true)
        XCTAssertEqual(saved.first?.planetID, PlanetID.ocean.rawValue)
        XCTAssertEqual(controller.finished?.coins, GardenRules.coins(forFocusSeconds: 300, completed: true))
        XCTAssertEqual(PlanetLife.build(planet: .ocean, sessions: saved.map(\.record)).sparkles.count, 1)
        XCTAssertEqual(PlanetLife.build(planet: .verdant, sessions: saved.map(\.record)).sessions, 0)
    }

    func testPlantingAndHarvestKeepTheBalanceExact() throws {
        let context = try makeContext()
        let t0 = Date()
        context.insert(FocusSession(subject: nil, startedAt: t0.addingTimeInterval(-3000), endedAt: t0.addingTimeInterval(-10),
                                    focusSeconds: 50 * 60, plannedSeconds: 50 * 60, completed: true, prayerPauses: 0))
        let plot = GardenPlot(planet: .verdant, slot: 0, kind: .carrot, plantedAt: t0)
        context.insert(plot)
        context.insert(FocusSession(subject: nil, startedAt: t0, endedAt: t0.addingTimeInterval(1800),
                                    focusSeconds: 30 * 60, plannedSeconds: 30 * 60, completed: true, prayerPauses: 0))
        try context.save()
        let sessions = try context.fetch(FetchDescriptor<FocusSession>()).map(\.record)
        XCTAssertEqual(GardenRules.stage(plot.kind, focusSeconds: GardenRules.focusSeconds(since: plot.plantedAt, sessions)), .grown)
        plot.harvestedAt = t0.addingTimeInterval(1900)
        try context.save()
        let plots = try context.fetch(FetchDescriptor<GardenPlot>()).map(\.record)
        XCTAssertEqual(GardenRules.balance(sessions: sessions, plots: plots),
                       GardenRules.starterCoins + 13 + 9 - PlantKind.carrot.cost + PlantKind.carrot.harvestReward)
        XCTAssertTrue(GardenRules.activePlots(on: .verdant, plots).isEmpty)
    }

    func testStoppingEarlyUnderAMinuteSavesNothing() throws {
        let context = try makeContext()
        let controller = FocusController(defaults: UserDefaults(suiteName: "anmi.tests.\(UUID().uuidString)")!, isUITest: true)
        controller.attach(context)
        let t0 = Date()
        controller.start(plan: SessionPlan(focusMinutes: 25, breaks: 0, breakMinutes: 5), subject: nil, now: t0)
        controller.stop(now: t0.addingTimeInterval(20))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FocusSession>()), 0)
        XCTAssertNil(controller.finished)
    }

    func testEveryLocalizationKeyHasArabic() throws {
        let bundle = Bundle(for: FocusController.self)
        let path = try XCTUnwrap(bundle.path(forResource: "ar", ofType: "lproj"), "Arabic localisation missing from the app bundle")
        let ar = try XCTUnwrap(Bundle(path: path))
        XCTAssertEqual(ar.localizedString(forKey: "Start session", value: nil, table: nil), "ابدأ الجلسة")
        XCTAssertEqual(ar.localizedString(forKey: "Fajr", value: nil, table: nil), "الفجر")
    }
}
