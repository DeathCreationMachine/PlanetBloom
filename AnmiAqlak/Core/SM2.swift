import Foundation

public enum ReviewGrade: Int, Sendable, CaseIterable {
    case again = 1
    case hard = 3
    case good = 4
    case easy = 5
}

public struct SM2State: Sendable, Equatable {
    public var ease: Double
    public var intervalDays: Int
    public var repetitions: Int

    public init(ease: Double = 2.5, intervalDays: Int = 0, repetitions: Int = 0) {
        self.ease = ease
        self.intervalDays = intervalDays
        self.repetitions = repetitions
    }
}

/// SuperMemo-2 scheduling. "Again" resets the card and shows it again today.
public enum SM2 {
    public static let minimumEase = 1.3

    public static func review(_ state: SM2State, grade: ReviewGrade) -> SM2State {
        let q = Double(grade.rawValue)
        let ease = max(minimumEase, state.ease + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02)))
        guard grade != .again else {
            return SM2State(ease: ease, intervalDays: 0, repetitions: 0)
        }
        let reps = state.repetitions + 1
        let interval: Int
        switch reps {
        case 1: interval = 1
        case 2: interval = 6
        default: interval = Int((Double(max(1, state.intervalDays)) * ease).rounded())
        }
        return SM2State(ease: ease, intervalDays: max(1, interval), repetitions: reps)
    }

    /// Cards with a zero interval are due now; others at the start of the day `intervalDays` ahead.
    public static func dueDate(for state: SM2State, reviewedAt now: Date, calendar: Calendar = .current) -> Date {
        guard state.intervalDays > 0 else { return now }
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: state.intervalDays, to: start) ?? now
    }
}
