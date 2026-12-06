import SwiftData
import SwiftUI

/// Pick a planet, watch it come alive with every finished session, tap it to garden on it.
struct PlanetsView: View {
    @Query(sort: \FocusSession.endedAt) private var sessions: [FocusSession]
    @Query private var plots: [GardenPlot]
    @AppStorage(SettingsKey.selectedPlanet) private var selectedRaw = PlanetID.verdant.rawValue
    @State private var visible: PlanetID?
    @State private var scrollX: CGFloat = 0
    @State private var path: [PlanetID] = []
    @Namespace private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var records: [SessionRecord] { sessions.map(\.record) }
    private var totalHours: Double { Double(StudyStats.totalSeconds(records)) / 3600 }
    private var selected: PlanetID { PlanetID(stored: selectedRaw) }
    private var current: PlanetID { visible ?? selected }

    var body: some View {
        NavigationStack(path: $path) {
            let records = self.records
            let balance = GardenRules.balance(sessions: records, plots: plots.map(\.record))
            ZStack {
                SpaceBackdrop(scroll: scrollX)
                VStack(spacing: Theme.spaceM) {
                    header(balance: balance)
                    carousel(records: records)
                    chips
                    infoCard(records: records)
                        .padding(.horizontal, Theme.spaceL)
                        .padding(.bottom, Theme.spaceS)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PlanetID.self) { planet in
                GardenView(planet: planet)
                    .navigationTransition(.zoom(sourceID: planet, in: zoom))
            }
            .onAppear { if visible == nil { visible = selected } }
        }
    }

    private func header(balance: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(loc("Your planets")).font(.largeTitle.weight(.bold)).fontDesign(.rounded).foregroundStyle(.white)
                Text(loc("%@ focused in total", Format.hours(totalHours))).font(.subheadline).foregroundStyle(Theme.skyMuted)
            }
            Spacer()
            CoinBadge(amount: balance).environment(\.colorScheme, .light)
        }
        .padding(.horizontal, Theme.spaceL)
        .padding(.top, Theme.spaceS)
    }

    private func carousel(records: [SessionRecord]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(PlanetID.allCases) { planet in
                    let locked = !planet.isUnlocked(totalHours: totalHours)
                    Button {
                        if locked { visible = planet } else { openGarden(planet) }
                    } label: {
                        PlanetStage(planet: planet, life: PlanetLife.build(planet: planet, sessions: records), locked: locked)
                            .overlay(alignment: .center) { if locked { lockBadge(planet) } }
                            .matchedTransitionSource(id: planet, in: zoom)
                            .contentShape(Circle())
                    }
                    .buttonStyle(SquishButtonStyle())
                    .containerRelativeFrame(.horizontal, count: 10, span: 8, spacing: 0)
                    .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                        content
                            .scaleEffect(phase.isIdentity ? 1 : 0.62)
                            .opacity(phase.isIdentity ? 1 : 0.55)
                    }
                    .id(planet)
                    .accessibilityIdentifier("planet_\(planet.rawValue)")
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 40, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $visible)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, x in scrollX = x }
        .frame(maxHeight: .infinity)
        .accessibilityIdentifier("planetCarousel")
        .sensoryFeedback(.selection, trigger: visible)
    }

    private func lockBadge(_ planet: PlanetID) -> some View {
        VStack(spacing: 4) {
            Image(systemName: "lock.fill").font(.title2)
            Text(loc("%@ of focus", Format.hours(planet.unlockHours))).font(.caption.weight(.semibold))
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityHidden(true)
    }

    private var chips: some View {
        HStack(spacing: 10) {
            ForEach(PlanetID.allCases) { planet in
                let locked = !planet.isUnlocked(totalHours: totalHours)
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8)) { visible = planet }
                } label: {
                    Image(planet.imageName).resizable().scaledToFit()
                        .saturation(locked ? 0 : 1).opacity(locked ? 0.5 : 1)
                        .frame(width: 34, height: 34)
                        .padding(4)
                        .background(Circle().fill(.white.opacity(current == planet ? 0.35 : 0.08)))
                        .overlay(Circle().stroke(.white.opacity(current == planet ? 0.95 : 0), lineWidth: 2))
                        .overlay(alignment: .bottomTrailing) {
                            if planet == selected { Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(.white, Theme.success) }
                            else if locked { Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(.white) }
                        }
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityLabel(planet.name)
                .accessibilityIdentifier("chip_\(planet.rawValue)")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func infoCard(records: [SessionRecord]) -> some View {
        let planet = current
        let life = PlanetLife.build(planet: planet, sessions: records)
        let locked = !planet.isUnlocked(totalHours: totalHours)
        return Card {
            HStack(alignment: .firstTextBaseline) {
                Text(planet.name).font(.title2.weight(.bold)).fontDesign(.rounded).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("planetName")
                Spacer()
                if planet == selected {
                    Label(loc("Growing here"), systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.success)
                }
            }
            Text(planet.tagline).font(.subheadline).foregroundStyle(Theme.textMuted)
            if locked {
                ProgressView(value: min(1, totalHours / planet.unlockHours))
                    .tint(Theme.accent)
                Text(loc("Unlocks after %@ of focus. %@ to go.", Format.hours(planet.unlockHours), Format.hours(max(0, planet.unlockHours - totalHours))))
                    .font(.footnote).foregroundStyle(Theme.textMuted)
            } else {
                HStack(spacing: Theme.spaceS) {
                    StatTile(title: loc("Stars"), value: life.sessions.formatted())
                    StatTile(title: loc("Moons"), value: life.moons.formatted())
                    StatTile(title: loc("Bloom level"), value: life.bloomLevel.formatted())
                }
                if life.sessions == 0 {
                    Label(loc("Finish a focus session here to add your first star."), systemImage: "sparkles")
                        .font(.footnote.weight(.medium)).foregroundStyle(Theme.accent)
                        .accessibilityIdentifier("firstStarHint")
                } else {
                    ProgressView(value: life.progressToNextBloom)
                        .tint(Theme.accent)
                        .accessibilityLabel(loc("Progress to the next bloom level"))
                }
                HStack(spacing: Theme.spaceS) {
                    if planet != selected {
                        Button(loc("Grow here")) { selectedRaw = planet.rawValue }
                            .buttonStyle(SecondaryButtonStyle())
                            .accessibilityIdentifier("growHere")
                    }
                    Button {
                        openGarden(planet)
                    } label: {
                        Label(loc("Open garden"), systemImage: "leaf.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("openGarden")
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: planet)
    }

    private func openGarden(_ planet: PlanetID) {
        guard planet.isUnlocked(totalHours: totalHours) else { return }
        if selectedRaw != planet.rawValue, path.isEmpty, visible != planet { visible = planet }
        path.append(planet)
    }
}
