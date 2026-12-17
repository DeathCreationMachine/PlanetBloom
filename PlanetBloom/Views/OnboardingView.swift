import SwiftUI

/// First launch: three short pages (planets, gardens, prayer) and the prayer city, then straight
/// into the first session. Shown once; everything here can be changed later in Settings.
struct OnboardingView: View {
    var onDone: () -> Void
    @AppStorage(SettingsKey.cityID) private var cityID = "riyadh"
    @AppStorage(SettingsKey.locationMode) private var locationMode = "city"
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            SpaceBackdrop()
            VStack(spacing: Theme.spaceL) {
                Label(loc("PlanetBloom"), systemImage: "leaf.fill")
                    .font(.title3.weight(.bold)).fontDesign(.rounded)
                    .foregroundStyle(.white)
                    .padding(.top, Theme.spaceL)
                    .accessibilityAddTraits(.isHeader)
                TabView(selection: $page) {
                    planetsPage.tag(0)
                    gardenPage.tag(1)
                    prayerPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .interactive))

                Button {
                    if page < 2 {
                        withAnimation(reduceMotion ? nil : .snappy) { page += 1 }
                    } else {
                        if locationMode != "gps" { locationMode = "city" }
                        onDone()
                    }
                } label: {
                    Text(page < 2 ? loc("Next") : loc("Start focusing"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Theme.spaceXL)
                .accessibilityIdentifier("onboardingNext")

                Button(loc("Skip")) { onDone() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.skyMuted)
                    .opacity(page < 2 ? 1 : 0)
                    .disabled(page == 2)
                    .padding(.bottom, Theme.spaceS)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding")
    }

    private func onboardingPage<Art: View>(_ title: String, _ message: String, @ViewBuilder art: () -> Art) -> some View {
        VStack(spacing: Theme.spaceL) {
            Spacer(minLength: 0)
            art()
            Text(title)
                .font(.largeTitle.weight(.bold)).fontDesign(.rounded)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.body)
                .foregroundStyle(Theme.skyMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.spaceXL)
        .padding(.bottom, 44)
    }

    private var planetsPage: some View {
        onboardingPage(loc("Your own little planet"),
             loc("Every session you finish adds a star around it. Seven planets to discover as your hours grow.")) {
            PlanetStage(planet: .verdant, life: .preview)
                .frame(width: 280, height: 260)
        }
    }

    private var gardenPage: some View {
        onboardingPage(loc("Focus grows a garden"),
             loc("Focus minutes earn seeds. Plant vegetables, fruit trees, date palms and roses: they grow while you study, and nothing ever wilts.")) {
            HStack(alignment: .bottom, spacing: -8) {
                ForEach([PlantKind.tomato, .palm, .roseRed, .strawberry], id: \.self) { kind in
                    Image(kind.imageName).resizable().scaledToFit()
                        .frame(width: kind == .palm ? 120 : 86)
                }
            }
            .frame(height: 170)
            .accessibilityHidden(true)
        }
    }

    private var prayerPage: some View {
        onboardingPage(loc("Prayer comes first"),
             loc("At the adhan your session pauses on its own and resumes after prayer. Prayer time never eats your breaks.")) {
            VStack(spacing: Theme.spaceM) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Theme.link)
                    .accessibilityHidden(true)
                HStack {
                    Text(loc("Prayer times for")).foregroundStyle(.white)
                    Picker(loc("City"), selection: $cityID) {
                        ForEach(SaudiCity.all) { city in
                            Text(city.name(arabic: isArabicUI)).tag(city.id)
                        }
                    }
                    .tint(Theme.link)
                    .accessibilityIdentifier("onboardingCity")
                }
                .padding(.horizontal, Theme.spaceL).padding(.vertical, Theme.spaceS)
                .background(.white.opacity(0.14), in: Capsule())
            }
            .frame(height: 170)
        }
    }
}

extension PlanetLife {
    /// A lively sample planet for onboarding.
    static var preview: PlanetLife { PlanetLife.build(planet: .verdant, sessions: []).with(sparkles: 14, moons: 1) }

    func with(sparkles count: Int, moons: Int) -> PlanetLife {
        var copy = self
        copy.sparkles = PlanetLife.sparkles(count: count)
        copy.moons = moons
        copy.glow = 0.8
        return copy
    }
}
