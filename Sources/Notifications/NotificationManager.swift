import UserNotifications
import Diagnostics

/// Thin wrapper around UNUserNotificationCenter for the DynamicNotch modules.
/// All notification scheduling is collected here so permission is requested
/// once and categories are registered in one place.
@MainActor
public final class NotificationManager: Sendable {

    public static let shared = NotificationManager()

    private let log = AppLogger(category: "Notifications")
    private let center = UNUserNotificationCenter.current()

    private init() {}

    // MARK: – Authorization

    public func requestAuthorization() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            log.info("Notification authorization: \(granted ? "granted" : "denied")")
        } catch {
            log.error("Failed to request notification authorization: \(error.localizedDescription)")
        }
    }

    public func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    // MARK: – Scheduling

    public func schedule(
        id: String,
        title: String,
        body: String,
        after interval: TimeInterval,
        sound: UNNotificationSound? = .default
    ) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let sound { content.sound = sound }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        do {
            try await center.add(request)
            log.debug("Scheduled notification '\(id)' in \(interval)s")
        } catch {
            log.error("Failed to schedule notification '\(id)': \(error.localizedDescription)")
        }
    }

    public func cancel(id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
        log.debug("Cancelled notification '\(id)'")
    }

    public func cancelAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        log.debug("Cancelled all notifications")
    }
}
