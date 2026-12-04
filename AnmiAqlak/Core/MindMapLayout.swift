import Foundation

/// "Grow your mind": every completed session lights a star. Stars gather around their subject
/// and link up into a constellation. Positions are a pure function of the session list, in a
/// unit square (0...1), so the picture is stable and nothing extra has to be stored.
public struct MindMap: Sendable, Equatable {
    public struct Star: Sendable, Equatable {
        public var id: UUID
        public var cluster: Int
        public var x: Double
        public var y: Double
        /// 1...3, grows with the session's focus time.
        public var size: Double
    }

    public struct Cluster: Sendable, Equatable {
        public var index: Int
        public var subjectID: UUID?
        public var x: Double
        public var y: Double
        public var starCount: Int
    }

    public struct Link: Sendable, Equatable {
        public var from: Int
        public var to: Int
    }

    public var clusters: [Cluster]
    public var stars: [Star]
    public var links: [Link]
    public var totalHours: Double
    public var level: Int
    public var progressToNextLevel: Double
}

public enum MindMapLayout {
    /// Hours needed to reach a level: 1 → 0 h, 2 → 1 h, 3 → 3 h, 4 → 6 h, 5 → 10 h …
    public static func hoursNeeded(forLevel level: Int) -> Double {
        let n = Double(max(1, level) - 1)
        return n * (n + 1) / 2
    }

    public static func level(forHours hours: Double) -> (level: Int, progress: Double) {
        var level = 1
        while hoursNeeded(forLevel: level + 1) <= hours, level < 200 { level += 1 }
        let lo = hoursNeeded(forLevel: level)
        let hi = hoursNeeded(forLevel: level + 1)
        return (level, min(1, max(0, (hours - lo) / (hi - lo))))
    }

    /// `subjects` gives the cluster order. Only completed sessions become stars, in time order.
    public static func build(subjects: [UUID?], sessions: [SessionRecord]) -> MindMap {
        let done = sessions.filter(\.completed).sorted { $0.endedAt < $1.endedAt }
        var order = subjects
        for s in done where !order.contains(s.subjectID) { order.append(s.subjectID) }
        order = order.filter { id in done.contains { $0.subjectID == id } }

        let k = order.count
        let ringRadius = k <= 1 ? 0.0 : (k == 2 ? 0.22 : 0.30)
        let maxR = k <= 1 ? 0.38 : (k == 2 ? 0.2 : (k <= 4 ? 0.17 : max(0.08, 0.7 / Double(k))))
        var clusters: [MindMap.Cluster] = []
        for (i, id) in order.enumerated() {
            let angle = 2 * Double.pi * Double(i) / Double(max(1, k)) - Double.pi / 2
            clusters.append(.init(index: i, subjectID: id,
                                  x: 0.5 + ringRadius * cos(angle),
                                  y: 0.5 + ringRadius * sin(angle),
                                  starCount: 0))
        }

        var stars: [MindMap.Star] = []
        var links: [MindMap.Link] = []
        var lastInCluster: [Int: [Int]] = [:]
        let golden = 2.399963229728653
        var totals: [Int: Int] = [:]
        for s in done { if let c = order.firstIndex(where: { $0 == s.subjectID }) { totals[c, default: 0] += 1 } }
        for s in done {
            guard let c = order.firstIndex(where: { $0 == s.subjectID }) else { continue }
            let j = clusters[c].starCount
            clusters[c].starCount += 1
            let jitter = unitJitter(s.id)
            // Sunflower spread over the whole cluster disc; the disc fills in as stars are added.
            let n = Double(max(totals[c] ?? 1, 10))
            let r = maxR * sqrt((Double(j) + 0.5) / n) * (0.9 + 0.2 * jitter.0)
            let theta = Double(j) * golden + jitter.1 * 0.5
            let x = min(0.97, max(0.03, clusters[c].x + r * cos(theta)))
            let y = min(0.97, max(0.03, clusters[c].y + r * sin(theta)))
            let size = 1 + min(2, Double(s.focusSeconds) / 3600)
            stars.append(.init(id: s.id, cluster: c, x: x, y: y, size: size))
            let idx = stars.count - 1
            let previous = lastInCluster[c, default: []]
            if let p = previous.last { links.append(.init(from: p, to: idx)) }
            if previous.count >= 3, j % 3 == 0 { links.append(.init(from: previous[previous.count - 3], to: idx)) }
            lastInCluster[c, default: []].append(idx)
        }
        // Bridge neighbouring subjects through their first stars, so the whole map is one network.
        let firsts = (0..<k).compactMap { lastInCluster[$0]?.first }
        if firsts.count > 1 {
            for i in 0..<firsts.count { links.append(.init(from: firsts[i], to: firsts[(i + 1) % firsts.count])) }
            if firsts.count == 2 { links.removeLast() }
        }

        let hours = Double(done.reduce(0) { $0 + $1.focusSeconds }) / 3600
        let lv = level(forHours: hours)
        return MindMap(clusters: clusters, stars: stars, links: links, totalHours: hours, level: lv.level, progressToNextLevel: lv.progress)
    }

    private static func unitJitter(_ id: UUID) -> (Double, Double) {
        let b = id.uuid
        return (Double(b.0) / 255, Double(b.1) / 255)
    }
}
