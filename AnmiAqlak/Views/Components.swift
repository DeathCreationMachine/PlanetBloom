import SwiftUI

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spaceM) { content }
            .padding(Theme.spaceL)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).stroke(Theme.border.opacity(0.7), lineWidth: 1))
            .shadow(color: Theme.accent.opacity(0.10), radius: 14, y: 6)
    }
}

/// Springy press feedback shared by the app's buttons.
private struct PressScale: ViewModifier {
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: pressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Theme.onAccent)
            .background(Theme.accentGradient, in: Capsule())
            .shadow(color: Theme.accent.opacity(0.35), radius: 12, y: 6)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .modifier(PressScale(pressed: configuration.isPressed))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Theme.accent)
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().stroke(Theme.accent.opacity(0.6), lineWidth: 1.5))
            .modifier(PressScale(pressed: configuration.isPressed))
    }
}

/// Any tappable art (planets, plots, chips) gets the same squish.
struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(PressScale(pressed: configuration.isPressed))
    }
}

struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spaceXS) {
            Text(value).font(.title3.weight(.bold).monospacedDigit()).fontDesign(.rounded).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(Theme.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.spaceM)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).stroke(Theme.border.opacity(0.7), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

struct SubjectDot: View {
    let colorIndex: Int

    var body: some View {
        Circle()
            .fill(Theme.subjectColor(colorIndex))
            .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 1))
            .frame(width: 12, height: 12)
            .accessibilityHidden(true)
    }
}

/// Seed coins, shown wherever they can be earned or spent.
struct CoinBadge: View {
    let amount: Int
    var prefix: String = ""

    var body: some View {
        HStack(spacing: 6) {
            Image("seed_coin").resizable().scaledToFit().frame(width: 22, height: 22).accessibilityHidden(true)
            Text(prefix + amount.formatted()).font(.headline.monospacedDigit()).fontDesign(.rounded).foregroundStyle(Theme.text)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(.thinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Theme.coin.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%lld seed coins", amount))
        .accessibilityIdentifier("coinBalance")
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        }
        .foregroundStyle(Theme.textMuted)
    }
}

/// Lavender paper with two soft colour blooms, so every screen feels bright and alive.
struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Theme.background
            GeometryReader { geo in
                let w = geo.size.width
                Circle().fill(Theme.stageBottom.opacity(scheme == .dark ? 0.16 : 0.22))
                    .frame(width: w * 0.9).blur(radius: 70)
                    .position(x: w * 0.95, y: geo.size.height * 0.05)
                Circle().fill(Theme.rgb(0x6EE7C8).opacity(scheme == .dark ? 0.10 : 0.20))
                    .frame(width: w * 0.8).blur(radius: 70)
                    .position(x: w * 0.0, y: geo.size.height * 0.85)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    func appBackground() -> some View { background(AppBackground()) }
}

/// Plays a soft UI sound if the user has sound effects on.
@MainActor enum UISound {
    static func play(_ name: String) {
        guard UserDefaults.standard.object(forKey: SettingsKey.soundEffects) as? Bool ?? true else { return }
        AudioService.shared.playEffect(name)
    }
}
