import Foundation

/// Looks up a key in Localizable.xcstrings. English source strings are the keys.
func loc(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: nil, table: nil)
}

func loc(_ key: String, _ args: any CVarArg...) -> String {
    String(format: loc(key), locale: Locale.current, arguments: args)
}

/// True when the app is showing its Arabic localisation.
var isArabicUI: Bool {
    Bundle.main.preferredLocalizations.first?.hasPrefix("ar") ?? false
}

extension PrayerName {
    var localizedName: String {
        switch self {
        case .fajr: loc("Fajr")
        case .dhuhr: loc("Dhuhr")
        case .asr: loc("Asr")
        case .maghrib: loc("Maghrib")
        case .isha: loc("Isha")
        }
    }
}

enum Format {
    /// "25 min" or "1 h 20 min"
    static func minutes(seconds: Int) -> String {
        let total = max(0, seconds) / 60
        if total >= 60 {
            return loc("%lld h %lld min", total / 60, total % 60)
        }
        return loc("%lld min", total)
    }

    static func hours(_ hours: Double) -> String {
        loc("%@ h", hours.formatted(.number.precision(.fractionLength(0...1))))
    }

    /// Countdown clock with localised digits: 24:59 or 1:04:59.
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        return Duration.seconds(s).formatted(.time(pattern: s >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
