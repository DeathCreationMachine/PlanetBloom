import SwiftData
import SwiftUI

/// "Grow your mind": every finished session lights a star; stars gather by subject and connect.
struct MindView: View {
    @Query(sort: \Subject.createdAt) private var subjects: [Subject]
    @Query(filter: #Predicate<FocusSession> { $0.completed }, sort: \FocusSession.endedAt) private var sessions: [FocusSession]

    var body: some View {
        NavigationStack {
            let records = sessions.map(\.record)
            let map = MindMapLayout.build(subjects: subjects.map { Optional($0.id) }, sessions: records)
            let colorFor: [Int: Int] = Dictionary(uniqueKeysWithValues: map.clusters.map { c in
                (c.index, subjects.first { $0.id == c.subjectID }?.colorIndex ?? 7)
            })
            ScrollView {
                VStack(spacing: Theme.spaceL) {
                    levelCard(map: map, records: records)
                    MindCanvas(map: map, colorFor: colorFor)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        .accessibilityElement()
                        .accessibilityLabel(loc("Your mind map: %lld stars across %lld subjects", map.stars.count, map.clusters.count))
                        .accessibilityIdentifier("mindCanvas")
                    if map.stars.isEmpty {
                        Text(loc("Finish your first focus session to light your first star."))
                            .font(.subheadline).foregroundStyle(Theme.textMuted).multilineTextAlignment(.center)
                    } else {
                        legend(map: map)
                    }
                }
                .padding(Theme.spaceL)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(loc("Your mind"))
        }
    }

    private func levelCard(map: MindMap, records: [SessionRecord]) -> some View {
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc("Level %lld", map.level)).font(.title2.weight(.bold)).foregroundStyle(Theme.text)
                    Text(loc("%@ focused · %lld stars", Format.hours(map.totalHours), map.stars.count))
                        .font(.subheadline).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(StudyStats.streak(now: .now, records).formatted()).font(.title2.weight(.bold)).foregroundStyle(Theme.accent)
                    Text(loc("day streak")).font(.caption).foregroundStyle(Theme.textMuted)
                }
            }
            ProgressView(value: map.progressToNextLevel)
                .tint(Theme.accent)
                .accessibilityLabel(loc("Progress to the next level"))
            Text(loc("Next level at %@", Format.hours(MindMapLayout.hoursNeeded(forLevel: map.level + 1))))
                .font(.caption).foregroundStyle(Theme.textMuted)
        }
    }

    private func legend(map: MindMap) -> some View {
        Card {
            ForEach(map.clusters, id: \.index) { cluster in
                let subject = subjects.first { $0.id == cluster.subjectID }
                HStack {
                    SubjectDot(colorIndex: subject?.colorIndex ?? 7)
                    Text(subject?.name ?? loc("No subject")).foregroundStyle(Theme.text).lineLimit(1)
                    Spacer()
                    Text(loc("%lld stars", cluster.starCount)).font(.subheadline).foregroundStyle(Theme.textMuted)
                }
            }
        }
    }
}

struct MindCanvas: View {
    let map: MindMap
    let colorFor: [Int: Int]

    var body: some View {
        Canvas { ctx, size in
            let side = min(size.width, size.height)
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * side, y: y * side) }

            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [Theme.skyHigh, Theme.sky]),
                                           center: CGPoint(x: size.width / 2, y: size.height / 2),
                                           startRadius: 0, endRadius: side * 0.75))

            // Faint background dust, fixed pattern so it never flickers.
            for i in 0..<70 {
                let x = Double((i * 73) % 100) / 100 + 0.005
                let y = Double((i * 37 + 11) % 100) / 100 + 0.005
                let r = 0.6 + Double(i % 3) * 0.3
                ctx.fill(Path(ellipseIn: CGRect(x: x * side - r, y: y * side - r, width: r * 2, height: r * 2)),
                         with: .color(Theme.starlight.opacity(0.12)))
            }

            if map.stars.isEmpty {
                let c = point(0.5, 0.5)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(Theme.skyMuted.opacity(0.5)))
                return
            }

            var lines = Path()
            for link in map.links {
                let a = map.stars[link.from], b = map.stars[link.to]
                lines.move(to: point(a.x, a.y))
                lines.addLine(to: point(b.x, b.y))
            }
            ctx.stroke(lines, with: .color(Theme.link.opacity(0.28)), lineWidth: 1)

            for star in map.stars {
                let color = Theme.subjectColor(colorFor[star.cluster] ?? 0)
                let c = point(star.x, star.y)
                let r = 1.6 + star.size * 1.4
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 3, y: c.y - r * 3, width: r * 6, height: r * 6)),
                         with: .radialGradient(Gradient(colors: [color.opacity(0.35), color.opacity(0)]), center: c, startRadius: 0, endRadius: r * 3))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.4, y: c.y - r * 0.4, width: r * 0.8, height: r * 0.8)), with: .color(Theme.starlight))
            }
        }
    }
}
