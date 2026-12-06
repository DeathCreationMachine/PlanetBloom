import Foundation

enum SettingsKey {
    static let locationMode = "prayer.locationMode"   // "city" or "gps"
    static let cityID = "prayer.cityID"
    static let latitude = "prayer.latitude"
    static let longitude = "prayer.longitude"
    static let timeZone = "prayer.timeZone"
    static let autoPause = "prayer.autoPause"
    static let autoResume = "prayer.autoResume"
    static let prayerPauseMinutes = "prayer.pauseMinutes"
    static let ramadanIsha = "prayer.ramadanIsha"
    static let defaultFocusMinutes = "session.defaultFocusMinutes"
    static let defaultBreakMinutes = "session.defaultBreakMinutes"
    static let haptics = "session.haptics"
    static let sound = "session.sound"
    static let soundVolume = "session.soundVolume"
    static let soundEffects = "app.soundEffects"
    static let selectedPlanet = "garden.selectedPlanet"
    static let onboarded = "app.onboarded"
    static let selectedSubjectID = "session.selectedSubjectID"
    static let activeSession = "session.active"
}

enum PrayerSettings {
    static func usesGPS(_ d: UserDefaults = .standard) -> Bool {
        d.string(forKey: SettingsKey.locationMode) == "gps" && d.object(forKey: SettingsKey.latitude) != nil
    }

    static func location(_ d: UserDefaults = .standard) -> PrayerLocation {
        if usesGPS(d) {
            return PrayerLocation(latitude: d.double(forKey: SettingsKey.latitude),
                                  longitude: d.double(forKey: SettingsKey.longitude),
                                  timeZoneID: d.string(forKey: SettingsKey.timeZone) ?? TimeZone.current.identifier)
        }
        return SaudiCity.city(id: d.string(forKey: SettingsKey.cityID) ?? "riyadh").location
    }

    static func placeName(_ d: UserDefaults = .standard) -> String {
        usesGPS(d) ? loc("My location") : SaudiCity.city(id: d.string(forKey: SettingsKey.cityID) ?? "riyadh").name(arabic: isArabicUI)
    }

    static func adhans(around now: Date, defaults d: UserDefaults = .standard) -> [AdhanEvent] {
        PrayerSchedule.adhans(around: now, at: location(d), ramadanIsha: d.bool(forKey: SettingsKey.ramadanIsha))
    }

    static func autoPause(_ d: UserDefaults = .standard) -> Bool { d.object(forKey: SettingsKey.autoPause) as? Bool ?? true }
    static func autoResume(_ d: UserDefaults = .standard) -> Bool { d.object(forKey: SettingsKey.autoResume) as? Bool ?? true }
    static func pauseMinutes(_ d: UserDefaults = .standard) -> Int { d.object(forKey: SettingsKey.prayerPauseMinutes) as? Int ?? 20 }
}
