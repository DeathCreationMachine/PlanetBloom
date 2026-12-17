import SwiftData
import SwiftUI

enum AppTab: String, Hashable {
    case focus, plan, subjects, planets, settings
}

@MainActor @Observable
final class AppRouter {
    var tab: AppTab = .focus
}

@main
struct PlanetBloomApp: App {
    @State private var focus: FocusController
    @State private var router = AppRouter()
    @State private var location = LocationService()
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer
    private let scenario: String?

    init() {
        var scenario: String?
        var tab: AppTab?
        #if DEBUG && targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-ui-scenario"), args.count > i + 1 { scenario = args[i + 1] }
        if let i = args.firstIndex(of: "-ui-tab"), args.count > i + 1 { tab = AppTab(rawValue: args[i + 1]) }
        #endif
        self.scenario = scenario
        let isUITest = scenario != nil
        if isUITest, let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
            // UI tests start inside the app, except the one that walks through onboarding.
            UserDefaults.standard.set(scenario != "onboarding", forKey: SettingsKey.onboarded)
        }
        do {
            container = try AppSchema.container(inMemory: isUITest)
        } catch {
            // A broken store must not brick the app: fall back to memory and keep going.
            container = try! AppSchema.container(inMemory: true)
        }
        let focus = FocusController(isUITest: isUITest)
        #if DEBUG
        if let scenario {
            let subjects = SampleData.seed(into: container.mainContext, scenario: scenario)
            focus.loadScenario(scenario, subject: subjects.first)
        }
        #endif
        _focus = State(initialValue: focus)
        let router = AppRouter()
        if let tab { router.tab = tab }
        _router = State(initialValue: router)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(focus)
                .environment(router)
                .environment(location)
                .onAppear { focus.attach(container.mainContext) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { focus.tick() }
                }
        }
        .modelContainer(container)
    }
}

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @AppStorage(SettingsKey.onboarded) private var onboarded = false

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab(loc("Focus"), systemImage: "timer", value: AppTab.focus) { FocusView() }
            Tab(loc("Plan"), systemImage: "checklist", value: AppTab.plan) { PlannerView() }
            Tab(loc("Subjects"), systemImage: "books.vertical", value: AppTab.subjects) { SubjectsView() }
            Tab(loc("Planets"), systemImage: "globe.europe.africa.fill", value: AppTab.planets) { PlanetsView() }
            Tab(loc("Settings"), systemImage: "gearshape", value: AppTab.settings) { SettingsView() }
        }
        .tint(Theme.accent)
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } })) {
            OnboardingView {
                router.tab = .focus
                onboarded = true
            }
        }
    }
}
