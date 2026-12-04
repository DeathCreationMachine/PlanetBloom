import Foundation
import Adhan

public struct PrayerLocation: Sendable, Codable, Equatable {
    public var latitude: Double
    public var longitude: Double
    public var timeZoneID: String

    public init(latitude: Double, longitude: Double, timeZoneID: String = "Asia/Riyadh") {
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneID = timeZoneID
    }

    /// Rounds to two decimals (about 1 km) so we never keep a precise position.
    public var coarse: PrayerLocation {
        PrayerLocation(latitude: (latitude * 100).rounded() / 100,
                       longitude: (longitude * 100).rounded() / 100,
                       timeZoneID: timeZoneID)
    }
}

/// Umm al-Qura prayer times, computed on the device with the Adhan library (MIT).
public enum PrayerSchedule {
    public static func adhans(on date: Date, at location: PrayerLocation, ramadanIsha: Bool = false) -> [AdhanEvent] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: location.timeZoneID) ?? .current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        var params = CalculationMethod.ummAlQura.params
        params.madhab = .shafi
        if ramadanIsha { params.ishaInterval = 120 }
        let coordinates = Coordinates(latitude: location.latitude, longitude: location.longitude)
        guard let times = PrayerTimes(coordinates: coordinates, date: components, calculationParameters: params) else {
            return []
        }
        return [
            AdhanEvent(prayer: .fajr, time: times.fajr),
            AdhanEvent(prayer: .dhuhr, time: times.dhuhr),
            AdhanEvent(prayer: .asr, time: times.asr),
            AdhanEvent(prayer: .maghrib, time: times.maghrib),
            AdhanEvent(prayer: .isha, time: times.isha)
        ]
    }

    /// Adhans from the start of yesterday through `days` days ahead, sorted.
    public static func adhans(around date: Date, days: Int = 2, at location: PrayerLocation, ramadanIsha: Bool = false) -> [AdhanEvent] {
        var result: [AdhanEvent] = []
        for offset in -1...days {
            guard let day = Calendar(identifier: .gregorian).date(byAdding: .day, value: offset, to: date) else { continue }
            result += adhans(on: day, at: location, ramadanIsha: ramadanIsha)
        }
        return result.sorted { $0.time < $1.time }
    }

    public static func next(after date: Date, in adhans: [AdhanEvent]) -> AdhanEvent? {
        adhans.filter { $0.time > date }.min { $0.time < $1.time }
    }
}

public struct SaudiCity: Sendable, Identifiable, Equatable {
    public var id: String
    public var nameAR: String
    public var nameEN: String
    public var latitude: Double
    public var longitude: Double

    public var location: PrayerLocation { PrayerLocation(latitude: latitude, longitude: longitude) }

    public func name(arabic: Bool) -> String { arabic ? nameAR : nameEN }

    public static let all: [SaudiCity] = [
        .init(id: "riyadh", nameAR: "الرياض", nameEN: "Riyadh", latitude: 24.7136, longitude: 46.6753),
        .init(id: "jeddah", nameAR: "جدة", nameEN: "Jeddah", latitude: 21.5433, longitude: 39.1728),
        .init(id: "makkah", nameAR: "مكة المكرمة", nameEN: "Makkah", latitude: 21.3891, longitude: 39.8579),
        .init(id: "madinah", nameAR: "المدينة المنورة", nameEN: "Madinah", latitude: 24.5247, longitude: 39.5692),
        .init(id: "dammam", nameAR: "الدمام", nameEN: "Dammam", latitude: 26.4207, longitude: 50.0888),
        .init(id: "khobar", nameAR: "الخبر", nameEN: "Al Khobar", latitude: 26.2172, longitude: 50.1971),
        .init(id: "qatif", nameAR: "القطيف", nameEN: "Qatif", latitude: 26.5652, longitude: 50.0124),
        .init(id: "jubail", nameAR: "الجبيل", nameEN: "Jubail", latitude: 27.0112, longitude: 49.6583),
        .init(id: "ahsa", nameAR: "الأحساء", nameEN: "Al Ahsa", latitude: 25.3833, longitude: 49.5867),
        .init(id: "taif", nameAR: "الطائف", nameEN: "Taif", latitude: 21.2703, longitude: 40.4158),
        .init(id: "tabuk", nameAR: "تبوك", nameEN: "Tabuk", latitude: 28.3835, longitude: 36.5662),
        .init(id: "abha", nameAR: "أبها", nameEN: "Abha", latitude: 18.2164, longitude: 42.5053),
        .init(id: "khamis", nameAR: "خميس مشيط", nameEN: "Khamis Mushait", latitude: 18.3000, longitude: 42.7333),
        .init(id: "buraydah", nameAR: "بريدة", nameEN: "Buraydah", latitude: 26.3260, longitude: 43.9750),
        .init(id: "unaizah", nameAR: "عنيزة", nameEN: "Unaizah", latitude: 26.0840, longitude: 43.9940),
        .init(id: "hail", nameAR: "حائل", nameEN: "Hail", latitude: 27.5114, longitude: 41.7208),
        .init(id: "jazan", nameAR: "جازان", nameEN: "Jazan", latitude: 16.8892, longitude: 42.5511),
        .init(id: "najran", nameAR: "نجران", nameEN: "Najran", latitude: 17.5656, longitude: 44.2289),
        .init(id: "yanbu", nameAR: "ينبع", nameEN: "Yanbu", latitude: 24.0890, longitude: 38.0618),
        .init(id: "baha", nameAR: "الباحة", nameEN: "Al Baha", latitude: 20.0129, longitude: 41.4677),
        .init(id: "sakaka", nameAR: "سكاكا", nameEN: "Sakaka", latitude: 29.9697, longitude: 40.2064),
        .init(id: "arar", nameAR: "عرعر", nameEN: "Arar", latitude: 30.9753, longitude: 41.0381),
        .init(id: "kharj", nameAR: "الخرج", nameEN: "Al Kharj", latitude: 24.1556, longitude: 47.3346)
    ]

    public static func city(id: String) -> SaudiCity {
        all.first { $0.id == id } ?? all[0]
    }
}
