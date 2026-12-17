import Foundation

/// A local calendar day encoded as yyyymmdd. Used as the planner's indexed filter column.
public enum DayKey {
    public static func key(for date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 2000) * 10_000 + (c.month ?? 1) * 100 + (c.day ?? 1)
    }

    public static func date(from key: Int, calendar: Calendar = .current) -> Date {
        var c = DateComponents()
        c.year = key / 10_000
        c.month = (key / 100) % 100
        c.day = key % 100
        c.hour = 12
        return calendar.date(from: c) ?? Date()
    }

    public static func adding(days: Int, to key: Int, calendar: Calendar = .current) -> Int {
        let d = calendar.date(byAdding: .day, value: days, to: date(from: key, calendar: calendar)) ?? Date()
        return self.key(for: d, calendar: calendar)
    }
}
