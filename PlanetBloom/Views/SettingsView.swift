import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(LocationService.self) private var location
    @AppStorage(SettingsKey.locationMode) private var locationMode = "city"
    @AppStorage(SettingsKey.cityID) private var cityID = "riyadh"
    @AppStorage(SettingsKey.autoPause) private var autoPause = true
    @AppStorage(SettingsKey.autoResume) private var autoResume = true
    @AppStorage(SettingsKey.prayerPauseMinutes) private var pauseMinutes = 20
    @AppStorage(SettingsKey.ramadanIsha) private var ramadanIsha = false
    @AppStorage(SettingsKey.defaultFocusMinutes) private var defaultFocus = 50
    @AppStorage(SettingsKey.defaultBreakMinutes) private var defaultBreak = 5
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.sound) private var sound = FocusSound.off.rawValue
    @AppStorage(SettingsKey.soundVolume) private var volume = 0.6
    @AppStorage(SettingsKey.soundEffects) private var soundEffects = true
    @State private var confirmErase = false

    private var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }
    private var version: String { "\(info["CFBundleShortVersionString"] as? String ?? "1.0") (\(info["CFBundleVersion"] as? String ?? "1"))" }

    var body: some View {
        NavigationStack {
            Form {
                prayerSection
                todaySection
                sessionSection
                AppLanguageSection()
                privacySection
                supportSection
                Section {
                    Button(loc("Erase all data"), role: .destructive) { confirmErase = true }
                } footer: {
                    Text(loc("PlanetBloom") + " · " + loc("Version %@", version))
                }
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle(loc("Settings"))
            .tint(Theme.accent)
            .accessibilityIdentifier("settingsForm")
            .confirmationDialog(loc("Erase all data?"), isPresented: $confirmErase, titleVisibility: .visible) {
                Button(loc("Erase everything"), role: .destructive, action: eraseAll)
            } message: {
                Text(loc("This deletes your subjects, sessions, tasks, cards and gardens from this iPhone. It cannot be undone."))
            }
        }
    }

    private var prayerSection: some View {
        Section {
            Picker(loc("Prayer times for"), selection: $locationMode) {
                Text(loc("A city")).tag("city")
                Text(loc("My location")).tag("gps")
            }
            if locationMode == "city" {
                Picker(loc("City"), selection: $cityID) {
                    ForEach(SaudiCity.all) { city in
                        Text(city.name(arabic: isArabicUI)).tag(city.id)
                    }
                }
            } else {
                Button {
                    Task { await updateLocation() }
                } label: {
                    HStack {
                        Text(loc("Update my location"))
                        Spacer()
                        if location.state == .locating { ProgressView() }
                    }
                }
                if location.state == .denied {
                    Text(loc("Location access is off. Choose a city, or allow location in the Settings app."))
                        .font(.footnote).foregroundStyle(Theme.danger)
                } else if location.state == .failed {
                    Text(loc("Could not find your location. Try again, or choose a city."))
                        .font(.footnote).foregroundStyle(Theme.danger)
                } else if !PrayerSettings.usesGPS() {
                    Text(loc("Until a location is found, Riyadh times are used."))
                        .font(.footnote).foregroundStyle(Theme.textMuted)
                }
            }
            Toggle(loc("Pause sessions at the adhan"), isOn: $autoPause)
            if autoPause {
                Toggle(loc("Resume automatically after prayer"), isOn: $autoResume)
                if autoResume {
                    Stepper(value: $pauseMinutes, in: 5...45, step: 5) {
                        HStack {
                            Text(loc("Prayer pause"))
                            Spacer()
                            Text(Format.minutes(seconds: pauseMinutes * 60)).foregroundStyle(Theme.textMuted)
                        }
                    }
                }
            }
            Toggle(loc("Ramadan: Isha 2 hours after Maghrib"), isOn: $ramadanIsha)
        } header: {
            Text(loc("Prayer"))
        } footer: {
            Text(loc("Times use the Umm al-Qura method and are calculated on this iPhone. Your location never leaves the device."))
        }
    }

    private var todaySection: some View {
        Section(loc("Today's prayer times")) {
            let now = Date.now
            let today = PrayerSchedule.adhans(on: now, at: PrayerSettings.location(), ramadanIsha: ramadanIsha)
            ForEach(today, id: \.prayer) { adhan in
                HStack {
                    Text(adhan.prayer.localizedName)
                    Spacer()
                    Text(Format.time(adhan.time)).monospacedDigit().foregroundStyle(Theme.textMuted)
                }
            }
            .id("\(cityID)-\(locationMode)-\(ramadanIsha)")
        }
    }

    private var sessionSection: some View {
        Section(loc("Sessions")) {
            Stepper(value: $defaultFocus, in: SessionPlan.focusRange, step: 5) {
                HStack {
                    Text(loc("Default focus time"))
                    Spacer()
                    Text(Format.minutes(seconds: defaultFocus * 60)).foregroundStyle(Theme.textMuted)
                }
            }
            Stepper(value: $defaultBreak, in: SessionPlan.breakLengthRange) {
                HStack {
                    Text(loc("Default break length"))
                    Spacer()
                    Text(Format.minutes(seconds: defaultBreak * 60)).foregroundStyle(Theme.textMuted)
                }
            }
            Picker(loc("Focus sound"), selection: $sound) {
                ForEach(FocusSound.allCases) { s in Text(s.title).tag(s.rawValue) }
            }
            if sound != FocusSound.off.rawValue {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(Theme.textMuted).accessibilityHidden(true)
                    Slider(value: $volume, in: 0...1).accessibilityLabel(loc("Volume"))
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(Theme.textMuted).accessibilityHidden(true)
                }
            }
            Toggle(loc("Haptics"), isOn: $haptics)
            Toggle(loc("Sound effects"), isOn: $soundEffects)
        }
    }

    private var privacySection: some View {
        Section(loc("Privacy")) {
            Label(loc("No account, no ads, no tracking, no analytics."), systemImage: "hand.raised.fill")
            Label(loc("Everything you add stays on this iPhone."), systemImage: "iphone")
            if let url = URL(string: info["AAPrivacyPolicyURL"] as? String ?? "") {
                Link(loc("Privacy policy"), destination: url)
            }
        }
    }

    private var supportSection: some View {
        Section(loc("Support")) {
            if let url = URL(string: info["AASupportURL"] as? String ?? "") {
                Link(loc("Help and support"), destination: url)
            }
            if let email = info["AASupportEmail"] as? String, let url = URL(string: "mailto:\(email)") {
                Link(loc("Email us"), destination: url)
            }
            NavigationLink(loc("Credits")) { CreditsView() }
                .accessibilityIdentifier("creditsLink")
        }
    }

    private func updateLocation() async {
        guard let found = await location.locateOnce() else { return }
        let d = UserDefaults.standard
        d.set(found.latitude, forKey: SettingsKey.latitude)
        d.set(found.longitude, forKey: SettingsKey.longitude)
        d.set(found.timeZoneID, forKey: SettingsKey.timeZone)
        locationMode = "gps"
    }

    private func eraseAll() {
        try? context.delete(model: FocusSession.self)
        try? context.delete(model: PlannerTask.self)
        try? context.delete(model: ReviewCard.self)
        try? context.delete(model: Subject.self)
        try? context.delete(model: GardenPlot.self)
        try? context.save()
    }
}
