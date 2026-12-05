import SwiftUI

/// A planet that looks alive: soft atmosphere glow, slow "breathing", sparkles on tilted
/// orbits (one per finished session) and moons. Sparkles behind the planet are drawn first.
struct PlanetStage: View {
    let planet: PlanetID
    let life: PlanetLife
    var locked = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let r = side * 0.32
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || locked)) { ctx in
                let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
                let breathe = 1 + 0.02 * sin(t * 2 * .pi / 4)
                ZStack {
                    glow(r: r, t: t)
                    orbitLayer(r: r, t: t, front: false)
                    Image(planet.imageName)
                        .resizable().scaledToFit()
                        .frame(width: r * 2.15, height: r * 2.15)
                        .scaleEffect(breathe)
                        .rotationEffect(.degrees(reduceMotion ? 0 : sin(t / 9) * 3))
                        .saturation(locked ? 0 : 1)
                        .opacity(locked ? 0.55 : 1)
                        .shadow(color: planet.glow.1.opacity(locked ? 0 : 0.55), radius: r * 0.25)
                    orbitLayer(r: r, t: t, front: true)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(locked ? loc("%@, locked", planet.name)
                                   : loc("%@: %lld stars, %lld moons", planet.name, life.sparkles.count, life.moons))
    }

    private func glow(r: CGFloat, t: Double) -> some View {
        let pulse = 0.9 + 0.1 * sin(t * 2 * .pi / 6)
        let strength = locked ? 0.15 : (0.45 + 0.55 * life.glow) * pulse
        return Circle()
            .fill(RadialGradient(colors: [planet.glow.0.opacity(0.75 * strength), planet.glow.1.opacity(0.35 * strength), .clear],
                                 center: .center, startRadius: r * 0.9, endRadius: r * 1.9))
            .frame(width: r * 3.8, height: r * 3.8)
    }

    private func orbitLayer(r rr0: CGFloat, t: Double, front: Bool) -> some View {
        let r = Double(rr0)
        let sparkles = life.sparkles
        let moons = life.moons
        let still = reduceMotion
        return Canvas { ctx, size in
            let cx = Double(size.width) / 2, cy = Double(size.height) / 2
            let tilt = 0.42
            for s in sparkles {
                let spin: Double = still ? 0 : t * 2 * Double.pi / s.period
                let a: Double = s.angle + spin
                guard (sin(a) > 0) == front else { continue }
                let orbit: Double = r * s.radius
                let px: Double = cx + cos(a) * orbit
                let py: Double = cy + sin(a) * orbit * tilt - r * 0.08
                let p = CGPoint(x: px, y: py)
                let tw: Double = still ? 1 : 0.75 + 0.25 * sin(t * 2.2 + s.twinkle * 6.28)
                let depth: Double = front ? 1.2 : 0.9
                let sz: Double = r * 0.10 * s.size * depth * tw
                let color = Self.sparkleColors[Int(s.twinkle * 10) % Self.sparkleColors.count]
                let haloOpacity: Double = 0.7 * (front ? 1 : 0.7)
                let halo = CGRect(x: px - sz * 2, y: py - sz * 2, width: sz * 4, height: sz * 4)
                ctx.fill(Path(ellipseIn: halo),
                         with: .radialGradient(Gradient(colors: [color.opacity(haloOpacity), .clear]), center: p, startRadius: 0, endRadius: CGFloat(sz * 2)))
                ctx.fill(Self.sparkle(at: p, size: CGFloat(sz)), with: .color(color.opacity(front ? 1 : 0.8)))
            }
            for m in 0..<moons {
                let md = Double(m)
                let period: Double = 30.0 + md * 14
                let spin: Double = still ? 0 : t * 2 * Double.pi / period
                let a: Double = md * 2.1 + spin
                guard (sin(a) > 0) == front else { continue }
                let orbit: Double = r * (1.55 + md * 0.18)
                let px: Double = cx + cos(a) * orbit
                let py: Double = cy + sin(a) * orbit * tilt
                let mr: Double = r * (0.13 - md * 0.02) * (front ? 1 : 0.85)
                let moonRect = CGRect(x: px - mr, y: py - mr, width: mr * 2, height: mr * 2)
                ctx.fill(Path(ellipseIn: moonRect),
                         with: .linearGradient(Gradient(colors: [Theme.rgb(0xFFF6D8), Theme.rgb(0xD9C9F2)]),
                                               startPoint: CGPoint(x: px - mr, y: py - mr), endPoint: CGPoint(x: px + mr, y: py + mr)))
                let crater = Theme.rgb(0xC9B8E8).opacity(0.8)
                ctx.fill(Path(ellipseIn: CGRect(x: px - mr * 0.1, y: py - mr * 0.45, width: mr * 0.35, height: mr * 0.35)), with: .color(crater))
                ctx.fill(Path(ellipseIn: CGRect(x: px - mr * 0.6, y: py + mr * 0.05, width: mr * 0.25, height: mr * 0.25)), with: .color(crater))
            }
        }
        .allowsHitTesting(false)
    }

    static let sparkleColors: [Color] = [.white, Theme.rgb(0xFFE89A), Theme.rgb(0xFFC2E0), Theme.rgb(0xB8F5E0), Theme.rgb(0xCFC2FF)]

    /// A soft four-point sparkle.
    nonisolated static func sparkle(at p: CGPoint, size s: CGFloat) -> Path {
        var path = Path()
        let k = s * 0.28
        path.move(to: CGPoint(x: p.x, y: p.y - s))
        path.addQuadCurve(to: CGPoint(x: p.x + s, y: p.y), control: CGPoint(x: p.x + k, y: p.y - k))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s), control: CGPoint(x: p.x + k, y: p.y + k))
        path.addQuadCurve(to: CGPoint(x: p.x - s, y: p.y), control: CGPoint(x: p.x - k, y: p.y + k))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - s), control: CGPoint(x: p.x - k, y: p.y - k))
        return path
    }
}

/// The bright twilight behind the planets: gradient plus three star layers that drift at
/// different speeds with the carousel (parallax) and twinkle.
struct SpaceBackdrop: View {
    var scroll: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            let scrollX = Double(scroll)
            Canvas { g, size in
                let w = Double(size.width), h = Double(size.height)
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [Theme.stageTop, Theme.stageMid, Theme.stageBottom]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                let clouds: [(Color, Double, Double)] = [(Theme.rgb(0xFF8FD1), 0.15, 0.25), (Theme.rgb(0x7FD8FF), 0.85, 0.45), (Theme.rgb(0xFFD36E), 0.5, 0.8)]
                for (i, cloud) in clouds.enumerated() {
                    let x: Double = w * cloud.1 - scrollX * 0.01 * Double(i + 1)
                    let y: Double = h * cloud.2
                    let rr: Double = w * 0.6
                    g.fill(Path(ellipseIn: CGRect(x: x - rr, y: y - rr, width: rr * 2, height: rr * 2)),
                           with: .radialGradient(Gradient(colors: [cloud.0.opacity(0.22), .clear]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: CGFloat(rr)))
                }
                let speeds: [Double] = [0.02, 0.06, 0.12]
                let counts = [60, 34, 16]
                for layer in 0..<3 {
                    let speed = speeds[layer]
                    for i in 0..<counts[layer] {
                        let seed = Double(i * 7919 + layer * 104_729)
                        let fx = (seed * 0.6180339).truncatingRemainder(dividingBy: 1)
                        let fy = (seed * 0.7548776).truncatingRemainder(dividingBy: 1)
                        var x: Double = fx * w - scrollX * speed
                        x = x.truncatingRemainder(dividingBy: w)
                        if x < 0 { x += w }
                        let y: Double = fy * h * 0.92
                        let tw: Double = 0.55 + 0.45 * sin(t * (1.2 + Double(layer) * 0.5) + seed)
                        let s: Double = (0.8 + Double(layer) * 0.9) * tw
                        if layer == 2 {
                            g.fill(PlanetStage.sparkle(at: CGPoint(x: x, y: y), size: CGFloat(s * 2.2)), with: .color(.white.opacity(0.85 * tw)))
                        } else {
                            g.fill(Path(ellipseIn: CGRect(x: x - s, y: y - s, width: s * 2, height: s * 2)), with: .color(.white.opacity(0.7 * tw)))
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
