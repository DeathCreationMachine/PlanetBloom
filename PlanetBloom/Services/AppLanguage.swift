import SwiftUI

/// Manual app language override: System / English / العربية.
/// The choice is written to the app's AppleLanguages preference, the same
/// setting iOS uses for the per-app language in iPhone Settings, so strings
/// and right-to-left layout switch together the next time the app opens.
/// "System" removes the override so the app follows the iPhone language again.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, en, ar
    var id: String { rawValue }

    static let storageKey = "appLanguageOverride"

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    /// True while the app is showing its Arabic localisation.
    static var isArabicNow: Bool {
        Bundle.main.preferredLocalizations.first?.hasPrefix("ar") ?? false
    }

    func title(arabicUI: Bool) -> String {
        switch self {
        case .system: return arabicUI ? "لغة النظام" : "System"
        case .en: return "English"
        case .ar: return "العربية"
        }
    }

    func apply() {
        let defaults = UserDefaults.standard
        defaults.set(rawValue, forKey: AppLanguage.storageKey)
        if self == .system {
            defaults.removeObject(forKey: "AppleLanguages")
        } else {
            defaults.set([rawValue], forKey: "AppleLanguages")
        }
    }

    static func restartMessage(arabicUI: Bool) -> String {
        arabicUI ? "أغلق التطبيق وافتحه مرة أخرى لتطبيق اللغة الجديدة." : "Close and reopen the app to apply the new language."
    }
}

/// Settings row: System / English / العربية.
struct AppLanguageSection: View {
    @State private var choice = AppLanguage.current
    @State private var showRestart = false
    private let arabicUI = AppLanguage.isArabicNow

    var body: some View {
        Section {
            Picker(selection: $choice) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(verbatim: lang.title(arabicUI: arabicUI)).tag(lang)
                }
            } label: {
                Label { Text(verbatim: arabicUI ? "اللغة" : "Language") } icon: { Image(systemName: "globe") }
            }
            .accessibilityIdentifier("appLanguagePicker")
            .onChange(of: choice) { _, newValue in
                newValue.apply()
                showRestart = true
            }
        } footer: {
            Text(verbatim: arabicUI ? "«لغة النظام» يتبع لغة iPhone." : "System follows your iPhone language.")
        }
        .alert(Text(verbatim: arabicUI ? "تم حفظ اللغة" : "Language saved"), isPresented: $showRestart) {
            Button(arabicUI ? "حسناً" : "OK", role: .cancel) {}
        } message: {
            Text(verbatim: AppLanguage.restartMessage(arabicUI: arabicUI))
        }
    }
}
