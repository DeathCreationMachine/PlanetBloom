import Foundation

public struct SessionRecord: Sendable, Equatable {
    public var id: UUID
    public var subjectID: UUID?
    public var endedAt: Date
    public var focusSeconds: Int
    public var completed: Bool
    /// The planet the session grew (raw `PlanetID`); nil means the first planet.
    public var planetID: String?

    public init(id: UUID = UUID(), subjectID: UUID?, endedAt: Date, focusSeconds: Int, completed: Bool, planetID: String? = nil) {
        self.id = id
        self.subjectID = subjectID
        self.endedAt = endedAt
        self.focusSeconds = focusSeconds
        self.completed = completed
        self.planetID = planetID
    }
}

public struct DayTotal: Sendable, Equatable, Identifiable {
    public var dayKey: Int
    public var date: Date
    public var seconds: Int
    public var id: Int { dayKey }
}

public enum StudyStats {
    /// A day counts toward the streak when it has at least this much focus.
    public static let streakThresholdSeconds = 60

    public static func seconds(onDay dayKey: Int, _ records: [SessionRecord], calendar: Calendar = .current) -> Int {
        records.filter { DayKey.key(for: $0.endedAt, calendar: calendar) == dayKey }.reduce(0) { $0 + $1.focusSeconds }
    }

    public static func lastDays(_ count: Int, endingAt now: Date, _ records: [SessionRecord], calendar: Calendar = .current) -> [DayTotal] {
        var byDay: [Int: Int] = [:]
        for r in records { byDay[DayKey.key(for: r.endedAt, calendar: calendar), default: 0] += r.focusSeconds }
        return (0..<count).reversed().compactMap { offset in
            guard let d = calendar.date(byAdding: .day, value: -offset, to: now) else { return nil }
            let key = DayKey.key(for: d, calendar: calendar)
            return DayTotal(dayKey: key, date: calendar.startOfDay(for: d), seconds: byDay[key] ?? 0)
        }
    }

    /// Focus in the current calendar week (the week start follows the user's locale; Sunday in Saudi Arabia).
    public static func weekSeconds(now: Date, _ records: [SessionRecord], calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return records.filter { week.contains($0.endedAt) }.reduce(0) { $0 + $1.focusSeconds }
    }

    /// Consecutive local days with focus, counting back from today (or from yesterday if today is still empty).
    public static func streak(now: Date, _ records: [SessionRecord], calendar: Calendar = .current) -> Int {
        var byDay: [Int: Int] = [:]
        for r in records { byDay[DayKey.key(for: r.endedAt, calendar: calendar), default: 0] += r.focusSeconds }
        func active(_ offset: Int) -> Bool {
            guard let d = calendar.date(byAdding: .day, value: -offset, to: now) else { return false }
            return (byDay[DayKey.key(for: d, calendar: calendar)] ?? 0) >= streakThresholdSeconds
        }
        var offset = active(0) ? 0 : 1
        var count = 0
        while active(offset) {
            count += 1
            offset += 1
        }
        return count
    }

    public static func totalSeconds(_ records: [SessionRecord]) -> Int {
        records.reduce(0) { $0 + $1.focusSeconds }
    }
}
