import KvotvaktCore
import UserNotifications

final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    func start() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func send(_ event: Alerts.Event, provider: Provider) {
        let content = UNMutableNotificationContent()
        content.title = provider.title
        switch event {
        case .warning(let limit):
            content.body = String(localized: "\(limit.title): \(limit.percentText) used")
        case .reset:
            content.body = String(localized: "A limit has reset.")
        }
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// Shows banners even while the panel is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
