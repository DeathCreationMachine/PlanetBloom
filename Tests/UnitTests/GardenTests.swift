import XCTest
#if canImport(PlanetBloomCore)
@testable import PlanetBloomCore
#else
@testable import PlanetBloom
#endif

final class PlanetTests: XCTestCase {
    private func session(_ minutes: Int, completed: Bool = true, planet: PlanetID? = .verdant, at t: Double = 0) -> SessionRecord {
        SessionRecord(subjectID: nil, endedAt: Date(timeIntervalSince1970: t), focusSeconds: minutes * 60, completed: completed, planetID: planet?.rawValue)
    }

    func testUnlocksFollowTotalHours() {
        XCTAssertTrue(PlanetID.verdant.isUnlocked(totalHours: 0))
        XCTAssertTrue(PlanetID.ocean.isUnlocked(totalHours: 0))
        XCTAssertFalse(PlanetID.candy.isUnlocked(totalHours: 1.99))
        XCTAssertTrue(PlanetID.candy.isUnlocked(totalHours: 2))
        XCTAssertFalse(PlanetID.nebula.isUnlocked(totalHours: 34.9))
        let hours = PlanetID.allCases.map(\.unlockHours)
        XCTAssertEqual(hours, hours.sorted(), "planets unlock in carousel order")
        XCTAssertGreaterThanOrEqual(PlanetID.allCases.count, 6)
    }

    func testUnknownStoredPlanetFallsBack() {
        XCTAssertEqual(PlanetID(stored: nil), .verdant)
        XCTAssertEqual(PlanetID(stored: "pluto"), .verdant)
        XCTAssertEqual(PlanetID(stored: "ember"), .ember)
    }

    func testLifeCountsOnlyCompletedSessionsOnThatPlanet() {
        var records = (0..<25).map { _ in session(30) }
        records += [session(30, completed: false), session(60, planet: .ocean), session(30, planet: nil)]
        let life = PlanetLife.build(planet: .verdant, sessions: records)
        XCTAssertEqual(life.sessions, 26, "nil planet counts as the first planet")
        XCTAssertEqual(life.moons, 2)
        XCTAssertEqual(life.sparkles.count, PlanetLife.maxSparkles)
        XCTAssertEqual(life.hours, 13, accuracy: 0.0001)
        XCTAssertEqual(life.bloomLevel, 5)
        XCTAssertEqual(PlanetLife.build(planet: .ocean, sessions: records).sessions, 1)
        XCTAssertEqual(PlanetLife.build(planet: .verdant, sessions: records), life, "deterministic")
    }

    func testEmptyPlanetAndBloomCurve() {
        let life = PlanetLife.build(planet: .frost, sessions: [])
        XCTAssertEqual(life.sparkles.count, 0)
        XCTAssertEqual(life.moons, 0)
        XCTAssertEqual(life.bloomLevel, 1)
        XCTAssertEqual(PlanetLife.bloom(forHours: 1).level, 2)
        XCTAssertEqual(PlanetLife.bloom(forHours: 2).progress, 0.5, accuracy: 0.0001)
        XCTAssertGreaterThan(life.glow, 0)
    }

    func testSparklesStayInTheirBand() {
        let s = PlanetLife.sparkles(count: 24)
        XCTAssertTrue(s.allSatisfy { (1.15...1.9).contains($0.radius) && (0.5...1.5).contains($0.size) && (0..<(2 * .pi)).contains($0.angle) })
        XCTAssertTrue(s.allSatisfy { $0.period >= 40 && (0...1).contains($0.depth) && (0..<1).contains($0.twinkle) })
        XCTAssertEqual(Set(s.map { Int($0.angle * 1000) }).count, 24, "no two sparkles overlap")
    }
}

final class GardenTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private func session(_ minutes: Int, completed: Bool = true, after seconds: Double) -> SessionRecord {
        SessionRecord(subjectID: nil, endedAt: t0.addingTimeInterval(seconds), focusSeconds: minutes * 60, completed: completed)
    }

    func testCoinsPerSession() {
        XCTAssertEqual(GardenRules.coins(forFocusSeconds: 50 * 60, completed: true), 13)
        XCTAssertEqual(GardenRules.coins(forFocusSeconds: 50 * 60, completed: false), 10)
        XCTAssertEqual(GardenRules.coins(forFocusSeconds: 4 * 60 + 59, completed: false), 0)
        XCTAssertEqual(GardenRules.coins(forFocusSeconds: -5, completed: false), 0)
    }

    func testBalanceSpendsAndHarvests() {
        let sessions = [session(50, after: -100), session(25, after: 100)]  // 13 + 8 = 21 coins
        XCTAssertEqual(GardenRules.balance(sessions: sessions, plots: []), GardenRules.starterCoins + 21)
        let carrot = PlotRecord(planetID: "verdant", slot: 0, kind: .carrot, plantedAt: t0)
        var harvested = PlotRecord(planetID: "verdant", slot: 1, kind: .tomato, plantedAt: t0)
        harvested.harvestedAt = t0.addingTimeInterval(500)
        let balance = GardenRules.balance(sessions: sessions, plots: [carrot, harvested])
        XCTAssertEqual(balance, GardenRules.starterCoins + 21 - 4 - 6 + PlantKind.tomato.harvestReward)
        XCTAssertGreaterThan(PlantKind.tomato.harvestReward, PlantKind.tomato.cost, "harvest pays back more than the seed")
    }

    func testStarterCoinsBuyAFirstPlant() {
        XCTAssertTrue(PlantKind.allCases.contains { $0.cost <= GardenRules.starterCoins })
    }

    func testGrowthOnlyCountsFocusAfterPlanting() {
        let sessions = [session(60, after: -10), session(10, after: 60), session(5, after: 120)]
        let secs = GardenRules.focusSeconds(since: t0, sessions)
        XCTAssertEqual(secs, 15 * 60)
        XCTAssertEqual(GardenRules.stage(.carrot, focusSeconds: 0), .seed)
        XCTAssertEqual(GardenRules.stage(.carrot, focusSeconds: secs), .young)     // 15 of 25 min
        XCTAssertEqual(GardenRules.minutesLeft(.carrot, focusSeconds: secs), 10)
        XCTAssertEqual(GardenRules.stage(.carrot, focusSeconds: 25 * 60), .grown)
        XCTAssertEqual(GardenRules.stage(.palm, focusSeconds: 25 * 60), .sprout)   // 25 of 150 min
        XCTAssertEqual(GardenRules.progress(.palm, focusSeconds: 10_000_000), 1)
        XCTAssertEqual(GardenRules.minutesLeft(.carrot, focusSeconds: 25 * 60 + 1), 0)
    }

    func testStagesAreMonotonic() {
        for kind in PlantKind.allCases {
            var last = GrowthStage.seed
            for minute in stride(from: 0, through: kind.growMinutes + 5, by: 1) {
                let s = GardenRules.stage(kind, focusSeconds: minute * 60)
                XCTAssertGreaterThanOrEqual(s, last, "\(kind) went backwards at \(minute) min")
                last = s
            }
            XCTAssertEqual(last, .grown)
        }
    }

    func testCatalogCoversEveryCategory() {
        for c in PlantCategory.allCases { XCTAssertTrue(PlantKind.allCases.contains { $0.category == c }, "\(c) empty") }
        XCTAssertTrue(PlantKind.allCases.contains(.palm), "dates are in the fruit trees")
    }

    func testActivePlotsIgnoreHarvestedAndOtherPlanets() {
        var old = PlotRecord(planetID: "verdant", slot: 2, kind: .carrot, plantedAt: t0)
        old.harvestedAt = t0.addingTimeInterval(10)
        let plots = [old,
                     PlotRecord(planetID: "verdant", slot: 2, kind: .roseRed, plantedAt: t0.addingTimeInterval(20)),
                     PlotRecord(planetID: "ocean", slot: 3, kind: .tulip, plantedAt: t0),
                     PlotRecord(planetID: "verdant", slot: 99, kind: .tulip, plantedAt: t0)]
        let active = GardenRules.activePlots(on: .verdant, plots)
        XCTAssertEqual(active.count, 1)
        XCTAssertEqual(active[2]?.kind, .roseRed)
    }

    func testNextToGrowPicksTheSoonest() {
        let plots = [PlotRecord(planetID: "verdant", slot: 0, kind: .palm, plantedAt: t0),
                     PlotRecord(planetID: "verdant", slot: 1, kind: .carrot, plantedAt: t0)]
        let next = GardenRules.nextToGrow(plots, sessions: [session(10, after: 30)])
        XCTAssertEqual(next?.0.kind, .carrot)
        XCTAssertEqual(next?.1, 15)
        XCTAssertNil(GardenRules.nextToGrow(plots, sessions: [session(200, after: 30)]), "nothing left to grow")
    }
}
