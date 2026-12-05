import SwiftData
import SwiftUI

/// The surface of a planet: 12 soil plots. Seeds cost coins earned by focusing, and plants grow
/// with every focus minute done after planting. Nothing ever wilts.
struct GardenView: View {
    let planet: PlanetID
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @Query(sort: \FocusSession.endedAt) private var sessions: [FocusSession]
    @Query private var plots: [GardenPlot]
    @State private var shopSlot: ShopTarget?
    @State private var detail: GardenPlot?
    @State private var planted = 0
    @State private var harvested = 0
    @State private var lastPlanted: Int?

    struct ShopTarget: Identifiable { let slot: Int; var id: Int { slot } }

    var body: some View {
        let records = sessions.map(\.record)
        let plotRecords = plots.map(\.record)
        let balance = GardenRules.balance(sessions: records, plots: plotRecords)
        let active = activePlots()
        let style = planet.garden
        ScrollView {
            VStack(spacing: Theme.spaceL) {
                header(balance: balance, records: records)
                nudge(records: records)
                bed(active: active, records: records)
                Text(loc("Plants grow with every focus minute. Nothing ever wilts."))
                    .font(.footnote).foregroundStyle(planet.gardenText.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
            .padding(Theme.spaceL)
        }
        .background(
            LinearGradient(colors: [style.skyTop, style.skyBottom, style.ground.opacity(0.5)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .navigationTitle(planet.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(item: $shopSlot) { target in
            SeedShop(balance: balance) { kind in plant(kind, in: target.slot, balance: balance) }
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(28)
        }
        .sheet(item: $detail) { plot in
            PlantDetail(plot: plot, focusSeconds: GardenRules.focusSeconds(since: plot.plantedAt, records)) { harvest(plot) }
                .presentationDetents([.medium])
                .presentationCornerRadius(28)
        }
        .sensoryFeedback(.success, trigger: planted) { _, _ in haptics }
        .sensoryFeedback(.success, trigger: harvested) { _, _ in haptics }
    }

    private func activePlots() -> [Int: GardenPlot] {
        var bySlot: [Int: GardenPlot] = [:]
        for p in plots where p.harvestedAt == nil && p.planetID == planet.rawValue && (0..<GardenRules.plotsPerPlanet).contains(p.slot) {
            if let e = bySlot[p.slot], e.plantedAt > p.plantedAt { continue }
            bySlot[p.slot] = p
        }
        return bySlot
    }

    private func header(balance: Int, records: [SessionRecord]) -> some View {
        let life = PlanetLife.build(planet: planet, sessions: records)
        return HStack(spacing: Theme.spaceM) {
            Image(planet.imageName).resizable().scaledToFit().frame(width: 52, height: 52)
                .shadow(color: planet.glow.1.opacity(0.5), radius: 8)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(loc("%@ garden", planet.name)).font(.title2.weight(.bold)).fontDesign(.rounded).foregroundStyle(planet.gardenText)
                Text(loc("Bloom level %lld · %lld stars", life.bloomLevel, life.sessions)).font(.subheadline).foregroundStyle(planet.gardenText.opacity(0.8))
            }
            Spacer()
            CoinBadge(amount: balance).environment(\.colorScheme, .light)
        }
    }

    @ViewBuilder
    private func nudge(records: [SessionRecord]) -> some View {
        let mine = plots.filter { $0.planetID == planet.rawValue }.map(\.record)
        let text: String = {
            if let next = GardenRules.nextToGrow(mine, sessions: records) {
                return loc("Next: your %@ is fully grown after %lld more focus minutes.", next.0.kind.name, next.1)
            }
            if mine.contains(where: { $0.harvestedAt == nil }) { return loc("Everything here is fully grown. Tap a plant to harvest it.") }
            return loc("Tap an empty plot to plant your first seed.")
        }()
        Label(text, systemImage: "sparkles")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.rgb(0x1E1A3A))
            .padding(Theme.spaceM)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .accessibilityIdentifier("gardenNudge")
    }

    private func bed(active: [Int: GardenPlot], records: [SessionRecord]) -> some View {
        let style = planet.garden
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(0..<GardenRules.plotsPerPlanet, id: \.self) { slot in
                let plot = active[slot]
                Button {
                    if let plot { detail = plot } else { shopSlot = ShopTarget(slot: slot) }
                } label: {
                    PlotTile(plot: plot,
                             focusSeconds: plot.map { GardenRules.focusSeconds(since: $0.plantedAt, records) } ?? 0,
                             justPlanted: lastPlanted == slot)
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityIdentifier("plot_\(slot)")
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(LinearGradient(colors: [style.ground, style.groundDark], startPoint: .top, endPoint: .bottom))
                .overlay(GroundSpeckles(color: style.groundDark).clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous)))
                .shadow(color: style.groundDark.opacity(0.45), radius: 0, y: 10)
                .shadow(color: .black.opacity(0.12), radius: 18, y: 14)
        )
        .accessibilityIdentifier("gardenGrid")
    }

    private func plant(_ kind: PlantKind, in slot: Int, balance: Int) {
        guard balance >= kind.cost, activePlots()[slot] == nil else { return }
        context.insert(GardenPlot(planet: planet, slot: slot, kind: kind))
        try? context.save()
        lastPlanted = slot
        planted += 1
        UISound.play("plant")
    }

    private func harvest(_ plot: GardenPlot) {
        plot.harvestedAt = Date()
        try? context.save()
        harvested += 1
        UISound.play("coin")
        detail = nil
    }
}

/// One soil plot: empty (tap to plant) or a plant at its growth stage with a tiny progress bar.
struct PlotTile: View {
    let plot: GardenPlot?
    let focusSeconds: Int
    let justPlanted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pop = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Theme.rgb(0x9A6440), Theme.rgb(0x6E4226)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.rgb(0x5A341C), lineWidth: 3))
                .overlay(furrows)
            if let plot {
                let stage = GardenRules.stage(plot.kind, focusSeconds: focusSeconds)
                PlantArt(kind: plot.kind, stage: stage)
                    .padding(6)
                    .scaleEffect(pop ? 1 : 0.2, anchor: .bottom)
                    .id(stage)
                    .onAppear {
                        if reduceMotion || !justPlanted { pop = true } else {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { pop = true }
                        }
                    }
                if justPlanted { DirtBurst() }
                VStack {
                    Spacer()
                    if stage == .grown {
                        Image(systemName: "sparkles").font(.caption.weight(.bold)).foregroundStyle(Theme.coin)
                            .padding(5).background(.white, in: Circle())
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    } else {
                        Capsule().fill(.black.opacity(0.25)).frame(height: 5)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in
                                    Capsule().fill(Theme.rgb(0x8EF07A)).frame(width: g.size.width * CGFloat(GardenRules.progress(plot.kind, focusSeconds: focusSeconds)))
                                }
                            }
                            .padding(.horizontal, 12)
                    }
                }
                .padding(6)
            } else {
                Image(systemName: "plus").font(.title2.weight(.bold)).foregroundStyle(.white.opacity(0.85))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.18), in: Circle())
            }
        }
        .aspectRatio(0.9, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }

    private var label: String {
        guard let plot else { return loc("Empty plot. Plant a seed") }
        let stage = GardenRules.stage(plot.kind, focusSeconds: focusSeconds)
        return "\(plot.kind.name), \(stage.name)"
    }

    private var furrows: some View {
        VStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { _ in Capsule().fill(.black.opacity(0.10)).frame(height: 3) }
        }
        .padding(.horizontal, 16)
        .allowsHitTesting(false)
    }
}

/// A one-shot burst of soil crumbs and green sparks when a seed goes in.
struct DirtBurst: View {
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { ctx in
                let p: Double = min(1, ctx.date.timeIntervalSince(start) / 0.8)
                Canvas { g, size in
                    guard p < 1 else { return }
                    let w = Double(size.width), h = Double(size.height)
                    let cx = w / 2, cy = h * 0.8
                    for i in 0..<12 {
                        let a: Double = -Double.pi * (0.1 + 0.8 * Double(i) / 11)
                        let speed: Double = w * (0.35 + 0.15 * Double(i % 3))
                        let x: Double = cx + cos(a) * speed * p
                        let fall: Double = h * 0.9 * p * p
                        let y: Double = cy + sin(a) * speed * p + fall
                        let base: Double = i % 4 == 0 ? 3.5 : 2.5
                        let r: Double = base * (1 - p * 0.6)
                        let color = i % 4 == 0 ? Theme.rgb(0x9BF27A) : Theme.rgb(0x8A5A36)
                        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                        g.fill(Path(ellipseIn: rect), with: .color(color.opacity(1 - p)))
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// Tiny grass and pebble specks on the garden bed (fixed pattern, no flicker).
struct GroundSpeckles: View {
    let color: Color
    var body: some View {
        Canvas { g, size in
            for i in 0..<70 {
                let fx = (Double(i) * 0.6180339).truncatingRemainder(dividingBy: 1)
                let fy = (Double(i) * 0.7548776).truncatingRemainder(dividingBy: 1)
                let r = 1.5 + Double(i % 3)
                let rect = CGRect(x: fx * Double(size.width), y: fy * Double(size.height), width: r * 2, height: r * 1.4)
                g.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.35)))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: Seed shop

struct SeedShop: View {
    let balance: Int
    let onPick: (PlantKind) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spaceL) {
                    ForEach(PlantCategory.allCases, id: \.self) { category in
                        Label(category.name, systemImage: category.symbol).font(.headline).foregroundStyle(Theme.text)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(PlantKind.allCases.filter { $0.category == category }) { kind in
                                seedCard(kind)
                            }
                        }
                    }
                }
                .padding(Theme.spaceL)
            }
            .appBackground()
            .navigationTitle(loc("Choose a seed"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { CoinBadge(amount: balance) }
                ToolbarItem(placement: .topBarLeading) { Button(loc("Close")) { dismiss() } }
            }
        }
        .accessibilityIdentifier("seedShop")
    }

    private func seedCard(_ kind: PlantKind) -> some View {
        let affordable = balance >= kind.cost
        return Button {
            onPick(kind)
            dismiss()
        } label: {
            VStack(spacing: 4) {
                Image(kind.imageName).resizable().scaledToFit().frame(height: 74).accessibilityHidden(true)
                Text(kind.name).font(.caption.weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Text(Format.minutes(seconds: kind.growMinutes * 60)).font(.caption2).foregroundStyle(Theme.textMuted)
                HStack(spacing: 3) {
                    Image("seed_coin").resizable().frame(width: 14, height: 14).accessibilityHidden(true)
                    Text(kind.cost.formatted()).font(.caption.weight(.bold).monospacedDigit())
                }
                .foregroundStyle(Theme.onCoin)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Theme.coin.opacity(0.35), in: Capsule())
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).stroke(Theme.border, lineWidth: 1))
            .opacity(affordable ? 1 : 0.45)
        }
        .buttonStyle(SquishButtonStyle())
        .disabled(!affordable)
        .accessibilityLabel(loc("%@, %lld coins, grows in %@", kind.name, kind.cost, Format.minutes(seconds: kind.growMinutes * 60)))
        .accessibilityIdentifier("seed_\(kind.rawValue)")
    }
}

// MARK: Plant detail

struct PlantDetail: View {
    let plot: GardenPlot
    let focusSeconds: Int
    let onHarvest: () -> Void

    var body: some View {
        let stage = GardenRules.stage(plot.kind, focusSeconds: focusSeconds)
        VStack(spacing: Theme.spaceM) {
            PlantArt(kind: plot.kind, stage: stage).frame(width: 150, height: 150)
            Text(plot.kind.name).font(.title2.weight(.bold)).fontDesign(.rounded).foregroundStyle(Theme.text)
            Text(stage.name).font(.subheadline.weight(.semibold)).foregroundStyle(stage == .grown ? Theme.success : Theme.accent)
            ProgressView(value: GardenRules.progress(plot.kind, focusSeconds: focusSeconds)).tint(Theme.success)
            if stage == .grown {
                Button {
                    onHarvest()
                } label: {
                    Label(loc("Harvest (+%lld coins)", plot.kind.harvestReward), systemImage: "basket.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("harvest")
            } else {
                Text(loc("Fully grown after %lld more focus minutes.", GardenRules.minutesLeft(plot.kind, focusSeconds: focusSeconds)))
                    .font(.subheadline).foregroundStyle(Theme.textMuted).multilineTextAlignment(.center)
            }
        }
        .padding(Theme.spaceXL)
        .accessibilityIdentifier("plantDetail")
    }
}
