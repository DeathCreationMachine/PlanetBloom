import Foundation

public enum PrayerName: String, Sendable, Codable, CaseIterable, Equatable {
    case fajr, dhuhr, asr, maghrib, isha
}

public struct AdhanEvent: Sendable, Codable, Equatable {
    public var prayer: PrayerName
    public var time: Date

    public init(prayer: PrayerName, time: Date) {
        self.prayer = prayer
        self.time = time
    }
}

/// The focus-session state machine. Pure value type, driven by wall-clock dates only:
/// `advance(to:adhans:)` replays any amount of elapsed time (for example after the app was
/// suspended) and stops exactly at an adhan that fell inside that window.
public struct FocusEngine: Sendable, Codable, Equatable {
    public enum Phase: Sendable, Codable, Equatable {
        case running
        case paused
        case prayer(PrayerName, since: Date)
        case finished
    }

    public enum StopReason: String, Sendable, Codable, Equatable {
        case segmentEnd
        case adhan
        case prayerOver
    }

    public struct Stop: Sendable, Equatable {
        public var date: Date
        public var reason: StopReason
        public var prayer: PrayerName?
        /// The segment kind that starts after this stop (nil when the session ends).
        public var next: SegmentKind?
    }

    public private(set) var plan: SessionPlan
    public private(set) var segments: [Segment]
    public private(set) var index: Int = 0
    /// Seconds left in the current segment, as of `anchor`.
    public private(set) var remaining: TimeInterval
    public private(set) var anchor: Date
    public private(set) var phase: Phase
    public private(set) var startedAt: Date
    public private(set) var focusedSeconds: TimeInterval = 0
    public private(set) var prayerPauses: Int = 0
    /// True when the student stopped before the plan finished.
    public private(set) var endedEarly = false

    public var autoPauseForPrayer: Bool
    /// Length of an automatic prayer pause. `nil` means the student resumes by hand.
    public var prayerPauseSeconds: TimeInterval?

    public init(plan: SessionPlan, start: Date, autoPauseForPrayer: Bool = true, prayerPauseSeconds: TimeInterval? = 20 * 60) {
        self.plan = plan
        self.segments = plan.segments
        self.remaining = TimeInterval(segments.first?.seconds ?? 0)
        self.anchor = start
        self.startedAt = start
        self.phase = .running
        self.autoPauseForPrayer = autoPauseForPrayer
        self.prayerPauseSeconds = prayerPauseSeconds
    }

    // MARK: Read

    public var currentSegment: Segment? { segments.indices.contains(index) ? segments[index] : nil }
    public var isFinished: Bool { phase == .finished }
    public var plannedFocusSeconds: Int { plan.focusMinutes * 60 }

    /// 1-based number of the current focus block, for "Focus 2 of 3".
    public var focusBlockNumber: Int {
        segments.prefix(index + 1).filter { $0.kind == .focus }.count
    }

    public func remaining(at now: Date) -> TimeInterval {
        guard phase == .running else { return max(0, remaining) }
        return max(0, remaining - max(0, now.timeIntervalSince(anchor)))
    }

    public func focused(at now: Date) -> TimeInterval {
        guard phase == .running, currentSegment?.kind == .focus else { return focusedSeconds }
        return focusedSeconds + min(remaining, max(0, now.timeIntervalSince(anchor)))
    }

    /// When an automatic prayer pause ends, if it does.
    public var prayerResumeDate: Date? {
        if case let .prayer(_, since) = phase, let p = prayerPauseSeconds { return since.addingTimeInterval(p) }
        return nil
    }

    /// The next moment the session will change on its own, assuming nobody touches it.
    public func nextStop(adhans: [AdhanEvent]) -> Stop? {
        switch phase {
        case .running:
            let segEnd = anchor.addingTimeInterval(remaining)
            if let a = firstAdhan(after: anchor, upTo: segEnd, in: adhans) {
                return Stop(date: a.time, reason: .adhan, prayer: a.prayer, next: nil)
            }
            let nextKind = segments.indices.contains(index + 1) ? segments[index + 1].kind : nil
            return Stop(date: segEnd, reason: .segmentEnd, prayer: nil, next: nextKind)
        case let .prayer(p, _):
            guard let resume = prayerResumeDate else { return nil }
            return Stop(date: resume, reason: .prayerOver, prayer: p, next: currentSegment?.kind)
        case .paused, .finished:
            return nil
        }
    }

    /// Future stops (up to `limit`) if the session runs untouched, for local notifications.
    public func projectedStops(adhans: [AdhanEvent], limit: Int = 24) -> [Stop] {
        var copy = self
        var stops: [Stop] = []
        while stops.count < limit, let stop = copy.nextStop(adhans: adhans) {
            stops.append(stop)
            copy.advance(to: stop.date, adhans: adhans)
            if copy.phase == .finished { break }
        }
        return stops
    }

    // MARK: Drive

    public mutating func advance(to now: Date, adhans: [AdhanEvent]) {
        var guardCount = 0
        while now > anchor, guardCount < 10_000 {
            guardCount += 1
            switch phase {
            case .running:
                let segEnd = anchor.addingTimeInterval(remaining)
                if autoPauseForPrayer, let a = firstAdhan(after: anchor, upTo: min(segEnd, now), in: adhans) {
                    consume(a.time.timeIntervalSince(anchor))
                    anchor = a.time
                    phase = .prayer(a.prayer, since: a.time)
                    prayerPauses += 1
                    continue
                }
                if segEnd <= now {
                    consume(remaining)
                    anchor = segEnd
                    moveToNextSegment()
                    if phase == .finished { return }
                    continue
                }
                consume(now.timeIntervalSince(anchor))
                anchor = now
                return
            case let .prayer(_, since):
                if let p = prayerPauseSeconds, since.addingTimeInterval(p) <= now {
                    anchor = since.addingTimeInterval(p)
                    phase = .running
                    continue
                }
                return
            case .paused, .finished:
                return
            }
        }
    }

    public mutating func pause(at now: Date, adhans: [AdhanEvent]) {
        advance(to: now, adhans: adhans)
        guard phase == .running else { return }
        phase = .paused
        anchor = now
    }

    /// Resumes after a manual pause or ends a prayer pause early ("done praying").
    public mutating func resume(at now: Date) {
        switch phase {
        case .paused, .prayer:
            phase = .running
            anchor = now
        case .running, .finished:
            break
        }
    }

    public mutating func skipBreak(at now: Date, adhans: [AdhanEvent]) {
        advance(to: now, adhans: adhans)
        guard phase == .running, currentSegment?.kind == .rest else { return }
        anchor = now
        moveToNextSegment()
    }

    /// Ends the session early. Returns false if it had already finished on its own.
    @discardableResult
    public mutating func stop(at now: Date, adhans: [AdhanEvent]) -> Bool {
        advance(to: now, adhans: adhans)
        if phase == .finished { return false }
        phase = .finished
        endedEarly = true
        anchor = now
        return true
    }

    // MARK: Private

    private mutating func consume(_ dt: TimeInterval) {
        let used = max(0, min(dt, remaining))
        if currentSegment?.kind == .focus { focusedSeconds += used }
        remaining -= used
    }

    private mutating func moveToNextSegment() {
        index += 1
        if segments.indices.contains(index) {
            remaining = TimeInterval(segments[index].seconds)
        } else {
            remaining = 0
            phase = .finished
        }
    }

    private func firstAdhan(after start: Date, upTo end: Date, in adhans: [AdhanEvent]) -> AdhanEvent? {
        adhans.filter { $0.time > start && $0.time <= end }.min { $0.time < $1.time }
    }
}
