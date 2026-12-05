import Foundation
import SwiftData

@Model
final class Subject {
    var id: UUID = UUID()
    var name: String = ""
    var colorIndex: Int = 0
    var archived: Bool = false
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \FocusSession.subject) var sessions: [FocusSession] = []
    @Relationship(deleteRule: .cascade, inverse: \ReviewCard.subject) var cards: [ReviewCard] = []

    init(name: String, colorIndex: Int, createdAt: Date = Date()) {
        self.id = UUID()
        self.name = name
        self.colorIndex = colorIndex
        self.createdAt = createdAt
    }
}

@Model
final class FocusSession {
    var id: UUID = UUID()
    var subject: Subject?
    var startedAt: Date = Date()
    var endedAt: Date = Date()
    var focusSeconds: Int = 0
    var plannedSeconds: Int = 0
    var completed: Bool = false
    var prayerPauses: Int = 0
    var note: String = ""
    /// Raw `PlanetID` this session grew. Added in v2 with a default, so older stores migrate as-is.
    var planetID: String = PlanetID.verdant.rawValue

    init(subject: Subject?, startedAt: Date, endedAt: Date, focusSeconds: Int, plannedSeconds: Int, completed: Bool, prayerPauses: Int, planetID: String = PlanetID.verdant.rawValue) {
        self.id = UUID()
        self.subject = subject
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.focusSeconds = focusSeconds
        self.plannedSeconds = plannedSeconds
        self.completed = completed
        self.prayerPauses = prayerPauses
        self.planetID = planetID
    }

    var record: SessionRecord {
        SessionRecord(id: id, subjectID: subject?.id, endedAt: endedAt, focusSeconds: focusSeconds, completed: completed, planetID: planetID)
    }
}

@Model
final class PlannerTask {
    #Index<PlannerTask>([\.dayKey, \.order])
    var id: UUID = UUID()
    var title: String = ""
    var dayKey: Int = 0
    var order: Double = 0
    var isDone: Bool = false
    var subjectID: UUID?
    var createdAt: Date = Date()

    init(title: String, dayKey: Int, order: Double, subjectID: UUID? = nil) {
        self.id = UUID()
        self.title = title
        self.dayKey = dayKey
        self.order = order
        self.subjectID = subjectID
        self.createdAt = Date()
    }
}

@Model
final class ReviewCard {
    #Index<ReviewCard>([\.dueAt])
    var id: UUID = UUID()
    var subject: Subject?
    var front: String = ""
    var back: String = ""
    var ease: Double = 2.5
    var intervalDays: Int = 0
    var repetitions: Int = 0
    var dueAt: Date = Date()
    var lastReviewedAt: Date?
    var createdAt: Date = Date()

    init(subject: Subject?, front: String, back: String, dueAt: Date = Date()) {
        self.id = UUID()
        self.subject = subject
        self.front = front
        self.back = back
        self.dueAt = dueAt
        self.createdAt = Date()
    }

    func apply(_ grade: ReviewGrade, at now: Date = Date()) {
        let next = SM2.review(SM2State(ease: ease, intervalDays: intervalDays, repetitions: repetitions), grade: grade)
        ease = next.ease
        intervalDays = next.intervalDays
        repetitions = next.repetitions
        dueAt = SM2.dueDate(for: next, reviewedAt: now)
        lastReviewedAt = now
    }
}

/// One plant in a planet's garden. Plots are never deleted: a harvested plot keeps its row (with
/// `harvestedAt`) so the coin balance, which is recomputed from history, stays exact.
@Model
final class GardenPlot {
    #Index<GardenPlot>([\.planetID])
    var id: UUID = UUID()
    var planetID: String = PlanetID.verdant.rawValue
    var slot: Int = 0
    var kindRaw: String = PlantKind.carrot.rawValue
    var plantedAt: Date = Date()
    var harvestedAt: Date?

    init(planet: PlanetID, slot: Int, kind: PlantKind, plantedAt: Date = Date()) {
        self.id = UUID()
        self.planetID = planet.rawValue
        self.slot = slot
        self.kindRaw = kind.rawValue
        self.plantedAt = plantedAt
    }

    var kind: PlantKind { PlantKind(rawValue: kindRaw) ?? .carrot }

    var record: PlotRecord {
        PlotRecord(planetID: planetID, slot: slot, kind: kind, plantedAt: plantedAt, harvestedAt: harvestedAt)
    }
}

enum AppSchema {
    static func container(inMemory: Bool) throws -> ModelContainer {
        if !inMemory, let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        }
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: Subject.self, FocusSession.self, PlannerTask.self, ReviewCard.self, GardenPlot.self, configurations: config)
    }
}
