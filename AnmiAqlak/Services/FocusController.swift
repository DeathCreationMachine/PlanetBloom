import Foundation
import Observation
import SwiftData

struct FinishedSummary: Identifiable, Equatable {
    let id: UUID
    let focusSeconds: Int
    let completed: Bool
    let subjectName: String
    let coins: Int
    let planet: PlanetID
}

private struct ActiveSession: Codable {
    var engine: FocusEngine
    var subjectID: UUID?
    var subjectName: String
    var adhans: [AdhanEvent]
}

/// Owns the running session: drives `FocusEngine` once a second, saves the result, and keeps
/// notifications, the Live Activity and the focus sound in step with the engine's phase.
@MainActor @Observable
final class FocusController {
    private(set) var engine: FocusEngine?
    private(set) var subjectID: UUID?
    private(set) var subjectName = ""
    private(set) var adhans: [AdhanEvent] = []
    var finished: FinishedSummary?
    /// Bumped on every phase change, for haptics.
    private(set) var feedback = 0

    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var context: ModelContext?
    private let defaults: UserDefaults
    let isUITest: Bool
    @ObservationIgnored private var lastSignature = ""

    init(defaults: UserDefaults = .standard, isUITest: Bool = false) {
        self.defaults = defaults
        self.isUITest = isUITest
        restore()
    }

    var isActive: Bool { engine.map { !$0.isFinished } ?? false }

    func nextAdhan(after date: Date) -> AdhanEvent? {
        PrayerSchedule.next(after: date, in: adhans)
    }

    func attach(_ context: ModelContext) {
        self.context = context
        if isActive {
            tick()
            if isActive { startTicker() }
        }
    }

    // MARK: Actions

    func start(plan: SessionPlan, subject: Subject?, now: Date = .now) {
        adhans = PrayerSettings.adhans(around: now, defaults: defaults)
        engine = FocusEngine(plan: plan, start: now,
                             autoPauseForPrayer: PrayerSettings.autoPause(defaults),
                             prayerPauseSeconds: PrayerSettings.autoResume(defaults) ? TimeInterval(PrayerSettings.pauseMinutes(defaults) * 60) : nil)
        subjectID = subject?.id
        subjectName = subject?.name ?? ""
        lastSignature = ""
        if !isUITest {
            Task {
                await NotificationService.shared.requestIfNeeded()
                self.stateChanged(force: true)
            }
        }
        startTicker()
        stateChanged(force: true)
    }

    func togglePause(now: Date = .now) {
        guard var e = engine else { return }
        if e.phase == .running {
            e.pause(at: now, adhans: adhans)
        } else {
            e.resume(at: now)
        }
        engine = e
        stateChanged()
    }

    /// Ends a prayer pause early.
    func donePraying(now: Date = .now) {
        guard var e = engine else { return }
        e.resume(at: now)
        engine = e
        stateChanged()
    }

    func skipBreak(now: Date = .now) {
        guard var e = engine else { return }
        e.skipBreak(at: now, adhans: adhans)
        engine = e
        stateChanged()
    }

    func stop(now: Date = .now) {
        guard var e = engine else { return }
        e.stop(at: now, adhans: adhans)
        finish(e)
    }

    func tick(now: Date = .now) {
        guard var e = engine, !e.isFinished else { return }
        e.advance(to: now, adhans: adhans)
        engine = e
        if e.isFinished {
            finish(e)
        } else {
            stateChanged()
        }
    }

    func saveNote(_ note: String, for sessionID: UUID) {
        guard let context else { return }
        let id = sessionID
        var descriptor = FetchDescriptor<FocusSession>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let session = try? context.fetch(descriptor).first {
            session.note = note
            try? context.save()
        }
    }

    // MARK: Private

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                self.tick()
            }
        }
    }

    private func finish(_ e: FocusEngine) {
        ticker?.cancel()
        ticker = nil
        let focus = Int(e.focusedSeconds)
        let completed = !e.endedEarly
        if (completed || focus >= 60), let context {
            let subject = fetchSubject(subjectID)
            let planet = PlanetID(stored: defaults.string(forKey: SettingsKey.selectedPlanet))
            let session = FocusSession(subject: subject, startedAt: e.startedAt, endedAt: e.anchor,
                                       focusSeconds: focus, plannedSeconds: e.plannedFocusSeconds,
                                       completed: completed, prayerPauses: e.prayerPauses, planetID: planet.rawValue)
            context.insert(session)
            try? context.save()
            finished = FinishedSummary(id: session.id, focusSeconds: focus, completed: completed, subjectName: subjectName,
                                       coins: GardenRules.coins(forFocusSeconds: focus, completed: completed), planet: planet)
        }
        engine = nil
        lastSignature = ""
        feedback += 1
        persist()
        AudioService.shared.stop()
        if completed, finished != nil, !isUITest { UISound.play("chime") }
        if !isUITest {
            NotificationService.shared.cancelAll()
            LiveActivityService.shared.endAll()
        }
    }

    private func fetchSubject(_ id: UUID?) -> Subject? {
        guard let id, let context else { return nil }
        var descriptor = FetchDescriptor<Subject>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func stateChanged(force: Bool = false) {
        guard let e = engine else { return }
        let signature = "\(e.index)|\(e.phase)"
        guard force || signature != lastSignature else { return }
        if !lastSignature.isEmpty { feedback += 1 }
        lastSignature = signature
        persist()

        let sound = FocusSound(rawValue: defaults.string(forKey: SettingsKey.sound) ?? "off") ?? .off
        let volume = defaults.object(forKey: SettingsKey.soundVolume) as? Double ?? 0.6
        let playing = e.phase == .running && e.currentSegment?.kind == .focus
        if !isUITest {
            AudioService.shared.update(sound: sound, playing: playing, volume: Float(volume))
            NotificationService.shared.schedule(alerts(for: e))
            LiveActivityService.shared.startOrUpdate(subject: subjectName.isEmpty ? loc("Focus session") : subjectName,
                                                     state: activityState(for: e))
        }
    }

    private func alerts(for e: FocusEngine) -> [ScheduledAlert] {
        e.projectedStops(adhans: adhans).map { stop in
            switch stop.reason {
            case .adhan:
                return ScheduledAlert(date: stop.date,
                                      title: loc("Time for %@ prayer", stop.prayer?.localizedName ?? ""),
                                      body: loc("Your session is paused. It continues after prayer."))
            case .prayerOver:
                return ScheduledAlert(date: stop.date, title: loc("Back to your session"), body: loc("The prayer pause is over. Your session has resumed."))
            case .segmentEnd:
                switch stop.next {
                case .rest?:
                    return ScheduledAlert(date: stop.date, title: loc("Break time"), body: loc("Stand up, stretch, drink some water."))
                case .focus?:
                    return ScheduledAlert(date: stop.date, title: loc("Back to focus"), body: loc("Your break is over."))
                case nil:
                    return ScheduledAlert(date: stop.date, title: loc("Session complete"), body: loc("A new star joins your planet, and your garden grows."))
                }
            }
        }
    }

    func activityState(for e: FocusEngine) -> FocusActivityAttributes.ContentState {
        let stop = e.nextStop(adhans: adhans)
        let blocks = e.plan.focusBlocks
        switch e.phase {
        case let .prayer(prayer, _):
            let detail = e.prayerResumeDate.map { loc("Resumes at %@", Format.time($0)) } ?? loc("Tap “Done praying” to continue")
            return .init(phase: "prayer", endsAt: e.prayerResumeDate, title: loc("Time for %@ prayer", prayer.localizedName), detail: detail)
        case .paused:
            return .init(phase: "paused", endsAt: nil, title: loc("Paused"), detail: Format.clock(e.remaining(at: .now)))
        case .running, .finished:
            let isRest = e.currentSegment?.kind == .rest
            let title = isRest ? loc("Break") : loc("Focus %lld of %lld", e.focusBlockNumber, blocks)
            var detail = loc("Until the next step")
            if let stop, stop.reason == .adhan, let prayer = stop.prayer {
                detail = loc("Pauses for %@ at %@", prayer.localizedName, Format.time(stop.date))
            }
            return .init(phase: isRest ? "rest" : "focus", endsAt: stop?.date, title: title, detail: detail)
        }
    }

    private func persist() {
        guard !isUITest else { return }
        if let engine, !engine.isFinished {
            let active = ActiveSession(engine: engine, subjectID: subjectID, subjectName: subjectName, adhans: adhans)
            defaults.set(try? JSONEncoder().encode(active), forKey: SettingsKey.activeSession)
        } else {
            defaults.removeObject(forKey: SettingsKey.activeSession)
        }
    }

    private func restore() {
        guard !isUITest, let data = defaults.data(forKey: SettingsKey.activeSession),
              let active = try? JSONDecoder().decode(ActiveSession.self, from: data) else { return }
        engine = active.engine
        subjectID = active.subjectID
        subjectName = active.subjectName
        adhans = active.adhans
    }

    // MARK: UI test scenarios (simulator debug builds only)

    #if DEBUG
    func loadScenario(_ name: String, subject: Subject?, now: Date = .now) {
        subjectID = subject?.id
        subjectName = subject?.name ?? ""
        switch name {
        case "running":
            adhans = [AdhanEvent(prayer: .asr, time: now.addingTimeInterval(38 * 60))]
            var e = FocusEngine(plan: SessionPlan(focusMinutes: 90, breaks: 1, breakMinutes: 10), start: now.addingTimeInterval(-(17 * 60 + 12)))
            e.advance(to: now, adhans: adhans)
            engine = e
        case "prayer":
            adhans = [AdhanEvent(prayer: .dhuhr, time: now.addingTimeInterval(-3 * 60))]
            var e = FocusEngine(plan: SessionPlan(focusMinutes: 60, breaks: 1, breakMinutes: 5), start: now.addingTimeInterval(-25 * 60), prayerPauseSeconds: 20 * 60)
            e.advance(to: now, adhans: adhans)
            engine = e
        default:
            return
        }
        lastSignature = ""
        startTicker()
    }
    #endif
}
