@preconcurrency import UserNotifications
import Foundation

struct ScheduledAlert: Sendable {
    var date: Date
    var title: String
    var body: String
}

/// Local notifications for the moments a session changes while the app is in the background.
@MainActor final class NotificationService {
    static let shared = NotificationService()
    private static let prefix = "anmi.session."
    private static let maxAlerts = 24
    private let center = UNUserNotificationCenter.current()
    private var pending: Task<Void, Never>?

    private init() {}

    func requestIfNeeded() async {
        let status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
    }

    func schedule(_ alerts: [ScheduledAlert]) {
        pending?.cancel()
        cancelAll()
        let center = center
        pending = Task {
            let status = await center.notificationSettings().authorizationStatus
            guard !Task.isCancelled, status == .authorized || status == .provisional else { return }
            for (i, alert) in alerts.prefix(Self.maxAlerts).enumerated() {
                let interval = alert.date.timeIntervalSinceNow
                guard interval > 1, !Task.isCancelled else { continue }
                let content = UNMutableNotificationContent()
                content.title = alert.title
                content.body = alert.body
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: Self.prefix + "\(i)", content: content, trigger: trigger))
            }
        }
    }

    func cancelAll() {
        center.removePendingNotificationRequests(withIdentifiers: (0..<Self.maxAlerts).map { Self.prefix + "\($0)" })
    }
}
