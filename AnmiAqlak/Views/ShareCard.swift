import UIKit
import SwiftUI

/// A bright square "my week" card to share to stories or chats. Rendered on the device; nothing
/// is uploaded anywhere.
struct WeekShareCard: View {
    let planet: PlanetID
    let weekSeconds: Int
    let streak: Int
    let stars: Int

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.stageTop, Theme.stageMid, Theme.stageBottom], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 18) {
                Text(loc("My study week")).font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Image(planet.imageName).resizable().scaledToFit().frame(width: 360, height: 360)
                    .shadow(color: planet.glow.1.opacity(0.6), radius: 30)
                HStack(spacing: 18) {
                    stat(Format.minutes(seconds: weekSeconds), loc("This week"))
                    stat(loc("%lld days", streak), loc("Streak"))
                    stat(stars.formatted(), loc("Stars"))
                }
                Text(loc("PlanetBloom · focus that pauses for prayer")).font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(48)
        }
        .frame(width: 1080, height: 1080)
        .environment(\.colorScheme, .light)
    }

    private func stat(_ value: String, _ title: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(title).font(.system(size: 22, weight: .medium, design: .rounded)).foregroundStyle(Theme.textMuted)
        }
        .frame(width: 280, height: 130)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    @MainActor
    func image() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 1
        guard let ui = renderer.uiImage else { return nil }
        return Image(uiImage: ui)
    }
}
