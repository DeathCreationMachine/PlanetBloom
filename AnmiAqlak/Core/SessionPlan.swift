import Foundation

public enum SegmentKind: String, Sendable, Codable, Equatable {
    case focus
    case rest
}

public struct Segment: Sendable, Codable, Equatable {
    public var kind: SegmentKind
    public var seconds: Int

    public init(kind: SegmentKind, seconds: Int) {
        self.kind = kind
        self.seconds = seconds
    }
}

/// What the student asked for: total focus time, how many breaks, and how long each break is.
public struct SessionPlan: Sendable, Codable, Equatable {
    public static let focusRange = 5...240
    public static let breakCountRange = 0...6
    public static let breakLengthRange = 3...30

    public var focusMinutes: Int
    public var breaks: Int
    public var breakMinutes: Int

    public init(focusMinutes: Int, breaks: Int, breakMinutes: Int) {
        self.focusMinutes = min(max(focusMinutes, Self.focusRange.lowerBound), Self.focusRange.upperBound)
        self.breaks = min(max(breaks, Self.breakCountRange.lowerBound), Self.breakCountRange.upperBound)
        self.breakMinutes = min(max(breakMinutes, Self.breakLengthRange.lowerBound), Self.breakLengthRange.upperBound)
    }

    /// One break for roughly every 50 minutes of focus: 50 → 0, 60 → 1, 120 → 2, 180 → 3, 240 → 4.
    public static func suggestedBreaks(forFocusMinutes minutes: Int) -> Int {
        min(Self.breakCountRange.upperBound, max(0, (minutes - 1) / 50))
    }

    /// Focus is split evenly into `breaks + 1` blocks with a break between each block.
    public var segments: [Segment] {
        let total = focusMinutes * 60
        let parts = breaks + 1
        let base = total / parts
        let remainder = total % parts
        var result: [Segment] = []
        for i in 0..<parts {
            result.append(Segment(kind: .focus, seconds: base + (i < remainder ? 1 : 0)))
            if i < parts - 1 {
                result.append(Segment(kind: .rest, seconds: breakMinutes * 60))
            }
        }
        return result
    }

    public var focusBlocks: Int { breaks + 1 }
}
