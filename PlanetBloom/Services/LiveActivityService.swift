@preconcurrency import ActivityKit
import Foundation

@MainActor final class LiveActivityService {
    static let shared = LiveActivityService()
    private init() {}

    func startOrUpdate(subject: String, state: FocusActivityAttributes.ContentState) {
        let content = ActivityContent(state: state, staleDate: state.endsAt?.addingTimeInterval(5))
        if let activity = Activity<FocusActivityAttributes>.activities.first(where: { $0.activityState == .active || $0.activityState == .stale }) {
            Task { await activity.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity<FocusActivityAttributes>.request(attributes: FocusActivityAttributes(subject: subject), content: content, pushType: nil)
    }

    func endAll() {
        let activities = Activity<FocusActivityAttributes>.activities
        guard !activities.isEmpty else { return }
        Task {
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
