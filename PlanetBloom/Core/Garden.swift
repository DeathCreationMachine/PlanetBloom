import Foundation

public enum PlantCategory: String, CaseIterable, Sendable {
    case vegetable, fruit, tree, flower
}

public enum PlantKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case carrot, tomato, eggplant, pumpkin
    case strawberry, watermelon, grapes
    case apple, orange, palm
    case tulip, sunflower, roseRed, rosePink
    public var id: String { rawValue }

    public var category: PlantCategory {
        switch self {
        case .carrot, .tomato, .eggplant, .pumpkin: .vegetable
        case .strawberry, .watermelon, .grapes: .fruit
        case .apple, .orange, .palm: .tree
        case .tulip, .sunflower, .roseRed, .rosePink: .flower
        }
    }

    /// Seed coins to plant it.
    public var cost: Int {
        switch self {
        case .carrot: 4
        case .tulip: 5
        case .tomato, .eggplant, .sunflower: 6
        case .pumpkin, .strawberry, .roseRed, .rosePink: 8
        case .watermelon: 10
        case .grapes: 12
        case .apple, .orange: 15
        case .palm: 20
        }
    }

    /// Focus minutes (done after planting) until it is fully grown.
    public var growMinutes: Int {
        switch self {
        case .carrot: 25
        case .tomato, .tulip: 30
        case .eggplant: 35
        case .strawberry, .sunflower: 40
        case .pumpkin: 45
        case .roseRed, .rosePink: 50
        case .watermelon: 60
        case .grapes: 75
        case .apple, .orange: 120
        case .palm: 150
        }
    }

    /// Coins back when a grown plant is harvested: the seed plus a little extra.
    public var harvestReward: Int { cost + max(2, cost / 2) }
}

public enum GrowthStage: Int, Comparable, Sendable, CaseIterable {
    case seed, sprout, young, grown
    public static func < (a: GrowthStage, b: GrowthStage) -> Bool { a.rawValue < b.rawValue }
}

public struct PlotRecord: Sendable, Equatable {
    public var planetID: String
    public var slot: Int
    public var kind: PlantKind
    public var plantedAt: Date
    public var harvestedAt: Date?

    public init(planetID: String, slot: Int, kind: PlantKind, plantedAt: Date, harvestedAt: Date? = nil) {
        self.planetID = planetID
        self.slot = slot
        self.kind = kind
        self.plantedAt = plantedAt
        self.harvestedAt = harvestedAt
    }
}

/// Seeds, growth and coins. Coins are never stored: the balance is always recomputed from the
/// sessions and plots, so it can never drift or go wrong after a crash.
public enum GardenRules {
    public static let plotsPerPlanet = 12
    /// A welcome gift so a new user can plant straight away and learn the loop.
    public static let starterCoins = 10
    public static let minutesPerCoin = 5
    public static let completionBonus = 3

    public static func coins(forFocusSeconds seconds: Int, completed: Bool) -> Int {
        max(0, seconds) / 60 / minutesPerCoin + (completed ? completionBonus : 0)
    }

    public static func earned(_ sessions: [SessionRecord]) -> Int {
        sessions.reduce(0) { $0 + coins(forFocusSeconds: $1.focusSeconds, completed: $1.completed) }
    }

    public static func balance(sessions: [SessionRecord], plots: [PlotRecord]) -> Int {
        let spent = plots.reduce(0) { $0 + $1.kind.cost }
        let harvested = plots.filter { $0.harvestedAt != nil }.reduce(0) { $0 + $1.kind.harvestReward }
        return starterCoins + earned(sessions) + harvested - spent
    }

    /// Focus done after the plant went in (any session, any planet: every minute helps).
    public static func focusSeconds(since date: Date, _ sessions: [SessionRecord]) -> Int {
        sessions.filter { $0.endedAt > date }.reduce(0) { $0 + $1.focusSeconds }
    }

    public static func progress(_ kind: PlantKind, focusSeconds: Int) -> Double {
        min(1, max(0, Double(focusSeconds) / Double(kind.growMinutes * 60)))
    }

    public static func stage(_ kind: PlantKind, focusSeconds: Int) -> GrowthStage {
        let p = progress(kind, focusSeconds: focusSeconds)
        if p >= 1 { return .grown }
        if p >= 0.5 { return .young }
        if p >= 0.12 { return .sprout }
        return .seed
    }

    public static func minutesLeft(_ kind: PlantKind, focusSeconds: Int) -> Int {
        let left = kind.growMinutes * 60 - focusSeconds
        return left <= 0 ? 0 : Int((Double(left) / 60).rounded(.up))
    }

    /// Plots that are still in the ground on a planet, by slot (a harvested plot is free again).
    public static func activePlots(on planet: PlanetID, _ plots: [PlotRecord]) -> [Int: PlotRecord] {
        var bySlot: [Int: PlotRecord] = [:]
        for p in plots where p.harvestedAt == nil && PlanetID(stored: p.planetID) == planet && (0..<plotsPerPlanet).contains(p.slot) {
            if let existing = bySlot[p.slot], existing.plantedAt > p.plantedAt { continue }
            bySlot[p.slot] = p
        }
        return bySlot
    }

    /// The plant that will be ready soonest, for the "one more session" nudge.
    public static func nextToGrow(_ plots: [PlotRecord], sessions: [SessionRecord]) -> (PlotRecord, Int)? {
        plots.filter { $0.harvestedAt == nil }
            .map { ($0, minutesLeft($0.kind, focusSeconds: focusSeconds(since: $0.plantedAt, sessions))) }
            .filter { $0.1 > 0 }
            .min { $0.1 < $1.1 }
    }
}
