import SwiftData
import SwiftUI

/// Top of the Focus tab: the planet this session grows and what finishing it earns.
struct GrowingCard: View {
    let focusMinutes: Int
    @Environment(AppRouter.self) private var router
    @AppStorage(SettingsKey.selectedPlanet) private var planetRaw = PlanetID.verdant.rawValue
    @Query(sort: \FocusSession.endedAt) private var sessions: [FocusSession]
    @Query private var plots: [GardenPlot]

    var body: some View {
        let planet = PlanetID(stored: planetRaw)
        let records = sessions.map(\.record)
        let life = PlanetLife.build(planet: planet, sessions: records)
        let next = GardenRules.nextToGrow(plots.map(\.record), sessions: records)
        Button {
            router.tab = .planets
        } label: {
            HStack(spacing: Theme.spaceM) {
                PlanetStage(planet: planet, life: life)
                    .frame(width: 104, height: 104)
                VStack(alignment: .leading, spacing: 4) {
                    Text(loc("Growing %@", planet.name)).font(.title3.weight(.bold)).fontDesign(.rounded).foregroundStyle(.white)
                    Text(loc("Finish %@ for +%lld seed coins and a new star.", Format.minutes(seconds: focusMinutes * 60),
                             GardenRules.coins(forFocusSeconds: focusMinutes * 60, completed: true)))
                        .font(.subheadline).foregroundStyle(Theme.skyMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    if let next {
                        Label(loc("%@: %lld min to go", next.0.kind.name, next.1), systemImage: "leaf.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(Theme.rgb(0xFFD36E))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").foregroundStyle(.white.opacity(0.7)).accessibilityHidden(true)
            }
            .padding(Theme.spaceM)
            .background(
                ZStack {
                    LinearGradient(colors: [Theme.stageTop, Theme.stageMid], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle().fill(Theme.stageBottom.opacity(0.45)).frame(width: 180).blur(radius: 40).offset(x: 120, y: 50)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            )
            .shadow(color: Theme.stageMid.opacity(0.35), radius: 16, y: 8)
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityIdentifier("growingCard")
    }
}

/// Chips for every focus sound (tap to hear a short preview) plus a volume slider.
struct SoundPicker: View {
    @Binding var sound: String
    @Binding var volume: Double
    @AppStorage(SettingsKey.haptics) private var haptics = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spaceM) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(FocusSound.allCases) { s in
                    let on = sound == s.rawValue
                    Button {
                        sound = s.rawValue
                        AudioService.shared.preview(s, volume: Float(volume))
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: s.symbol).font(.title3)
                            Text(s.title).font(.caption.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .padding(.horizontal, 4)
                        .foregroundStyle(on ? Theme.onAccent : Theme.text)
                        .background {
                            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                                .fill(on ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.background))
                        }
                        .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).stroke(on ? .clear : Theme.border, lineWidth: 1))
                    }
                    .buttonStyle(SquishButtonStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("sound_\(s.rawValue)")
                }
            }
            .sensoryFeedback(.selection, trigger: sound) { _, _ in haptics }
            if sound != FocusSound.off.rawValue {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(Theme.textMuted).accessibilityHidden(true)
                    Slider(value: $volume, in: 0...1, onEditingChanged: { editing in
                        if !editing, let s = FocusSound(rawValue: sound) { AudioService.shared.preview(s, volume: Float(volume)) }
                    })
                    .tint(Theme.accent)
                    .accessibilityLabel(loc("Volume"))
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(Theme.textMuted).accessibilityHidden(true)
                }
            }
        }
    }
}

/// Confetti of sparkles behind the planet when a session is finished (skipped with Reduce Motion).
struct CelebrationBurst: View {
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { ctx in
                let p: Double = min(1, ctx.date.timeIntervalSince(start) / 1.4)
                Canvas { g, size in
                    guard p < 1 else { return }
                    let cx = Double(size.width) / 2, cy = Double(size.height) / 2
                    let eased: Double = 1 - pow(1 - p, 3)
                    let colors = PlanetStage.sparkleColors
                    for i in 0..<18 {
                        let a: Double = Double(i) / 18 * 2 * Double.pi
                        let d: Double = (60 + Double(i % 3) * 22) * eased
                        let drop: Double = 30 * p * p
                        let pt = CGPoint(x: cx + cos(a) * d, y: cy + sin(a) * d + drop)
                        let tint: Color = i % 3 == 0 ? Theme.coin : (i % 3 == 1 ? Theme.rgb(0xFF6FB5) : Theme.accent)
                        let color: Color = i % 2 == 0 ? tint : colors[(i + 1) % colors.count]
                        let size: Double = 7 * (1 - p * 0.5)
                        g.fill(PlanetStage.sparkle(at: pt, size: CGFloat(size)), with: .color(color.opacity(1 - p)))
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}
