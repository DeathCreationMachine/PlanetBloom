import ActivityKit
import Foundation

/// Lock Screen / Dynamic Island countdown. Text is localised by the app before it is sent.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// focus, rest, prayer or paused
        var phase: String
        /// The next automatic stop (segment end or adhan). nil while paused.
        var endsAt: Date?
        var title: String
        var detail: String
    }

    var subject: String
}
