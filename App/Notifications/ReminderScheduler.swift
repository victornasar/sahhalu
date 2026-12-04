import Foundation
import SahhaluCore
import UserNotifications

/// Owns everything that touches UNUserNotificationCenter.
/// Planned reminders are replaced as a whole; snoozes are one-offs and left alone.
@MainActor
final class ReminderScheduler {
    enum Category {
        static let dua = "sahhalu.dua"
    }

    enum Action {
        static let markDone = "sahhalu.mark-done"
        static let snooze = "sahhalu.snooze"
    }

    private static let snoozePrefix = "sahhalu.snooze."

    private let center = UNUserNotificationCenter.current()
    private let responder = NotificationResponder()
    private var queue: Task<Void, Never>?

    init() {
        center.delegate = responder
    }

    func registerCategories() {
        let snoozeMinutes = Int(ReminderSettings.snoozeInterval / 60)
        let snoozeTitle = "Snooze \(snoozeMinutes) minutes"

        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: Category.dua,
                actions: [
                    UNNotificationAction(identifier: Action.markDone, title: "Made dua"),
                    UNNotificationAction(identifier: Action.snooze, title: snoozeTitle),
                ],
                intentIdentifiers: []
            ),
        ])
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert])) ?? false
    }

    func replacePlan(_ plan: [PlannedReminder]) {
        let previous = queue
        queue = Task { @MainActor [center] in
            await previous?.value

            let pending = await center.pendingNotificationRequests()
            let stale = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: stale)

            let calendar = Calendar.current
            for item in plan {
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let request = UNNotificationRequest(
                    identifier: item.id,
                    content: Self.content(),
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }

    func snooze() {
        let request = UNNotificationRequest(
            identifier: Self.snoozePrefix + UUID().uuidString,
            content: Self.content(),
            trigger: UNTimeIntervalNotificationTrigger(
                timeInterval: ReminderSettings.snoozeInterval,
                repeats: false
            )
        )
        Task { [center] in
            try? await center.add(request)
        }
    }

    private static func content() -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Sahhalu"
        content.body = "A moment for dua, whenever you're ready."
        content.threadIdentifier = "sahhalu"
        content.categoryIdentifier = Category.dua
        content.interruptionLevel = .passive
        return content
    }
}

final class NotificationResponder: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        completionHandler()
        Task { @MainActor in
            AppStore.shared.handleNotificationAction(action)
        }
    }
}
