import Foundation

/// The little worlds you grow by focusing. Pure data and maths: no UI, no storage.
public enum PlanetID: String, CaseIterable, Codable, Sendable, Identifiable {
    case verdant, ocean, candy, dune, frost, ember, nebula
    public var id: String { rawValue }

    /// Total focus hours (all planets) needed before this planet can be chosen.
    public var unlockHours: Double {
        switch self {
        case .verdant, .ocean: 0
        case .candy: 2
        case .dune: 5
        case .frost: 10
        case .ember: 20
        case .nebula: 35
        }
    }

    public func isUnlocked(totalHours: Double) -> Bool { totalHours + 1e-9 >= unlockHours }

    /// Stored session values that are unknown or empty fall back to the first planet.
    public init(stored: String?) { self = stored.flatMap(PlanetID.init(rawValue:)) ?? .verdant }
}

public struct PlanetLife: Sendable, Equatable {
    public struct Sparkle: Sendable, Equatable {
        /// Orbit angle in radians at time 0.
        public var angle: Double
        /// Distance from the planet centre, in planet radii (1.15...1.9).
        public var radius: Double
        /// 0.5...1.5
        public var size: Double
        /// Seconds per orbit (slow; the inner ones a little faster).
        public var period: Double
        /// 0...1, offsets the twinkle so stars do not blink together.
        public var twinkle: Double
        /// 0 (far, moves less) ... 1 (near), used for parallax.
        public var depth: Double
    }

    public var planet: PlanetID
    public var sessions: Int
    public var hours: Double
    public var bloomLevel: Int
    public var progressToNextBloom: Double
    public var moons: Int
    /// 0...1, how bright the atmosphere glow is.
    public var glow: Double
    public var sparkles: [Sparkle]

    public static let maxSparkles = 24
    public static let sessionsPerMoon = 10
    public static let maxMoons = 3

    /// Hours on one planet to reach a bloom level: 1 → 0 h, 2 → 1 h, 3 → 3 h, 4 → 6 h, 5 → 10 h …
    public static func hoursNeeded(forBloom level: Int) -> Double {
        let n = Double(max(1, level) - 1)
        return n * (n + 1) / 2
    }

    public static func bloom(forHours hours: Double) -> (level: Int, progress: Double) {
        var level = 1
        while hoursNeeded(forBloom: level + 1) <= hours, level < 200 { level += 1 }
        let lo = hoursNeeded(forBloom: level), hi = hoursNeeded(forBloom: level + 1)
        return (level, min(1, max(0, (hours - lo) / (hi - lo))))
    }

    /// Only completed sessions that were grown on `planet` count. Positions are a pure function
    /// of the count, so the picture is stable and nothing extra is stored.
    public static func build(planet: PlanetID, sessions: [SessionRecord]) -> PlanetLife {
        let mine = sessions.filter { $0.completed && PlanetID(stored: $0.planetID) == planet }
        let hours = Double(mine.reduce(0) { $0 + $1.focusSeconds }) / 3600
        let bloom = bloom(forHours: hours)
        let count = min(maxSparkles, mine.count)
        return PlanetLife(planet: planet, sessions: mine.count, hours: hours,
                          bloomLevel: bloom.level, progressToNextBloom: bloom.progress,
                          moons: min(maxMoons, mine.count / sessionsPerMoon),
                          glow: min(1, 0.25 + hours / 12),
                          sparkles: sparkles(count: count))
    }

    public static func sparkles(count: Int) -> [Sparkle] {
        let golden = 2.399963229728653
        return (0..<max(0, count)).map { i in
            let u = Double(i)
            let ring = (u * 0.61803398875).truncatingRemainder(dividingBy: 1) // low-discrepancy 0...1
            let radius = 1.15 + 0.75 * ring
            return Sparkle(angle: (u * golden).truncatingRemainder(dividingBy: 2 * .pi),
                           radius: radius,
                           size: 0.5 + (u * 0.38196601125).truncatingRemainder(dividingBy: 1),
                           period: 40 + 50 * ring,
                           twinkle: (u * 0.7548776662).truncatingRemainder(dividingBy: 1),
                           depth: 1 - ring)
        }
    }
}
