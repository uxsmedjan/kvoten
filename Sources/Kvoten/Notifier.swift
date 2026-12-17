import KvotenCore
import UserNotifications

final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    func start() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func sendReset(_ limits: [Limit], provider: Provider) {
        let content = UNMutableNotificationContent()
        content.title = provider.title
        content.body = String(localized: "Reset: \(limits.map(\.title).joined(separator: ", "))")
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// Shows banners even while the panel is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
