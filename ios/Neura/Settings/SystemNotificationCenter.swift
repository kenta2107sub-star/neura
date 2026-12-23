import Foundation
import NeuraCore
import UserNotifications

/// iOS の通知。
@MainActor
final class SystemNotificationCenter: NotificationCenterProtocol {
    func permission() async -> ReminderPermission {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return switch status {
        case .denied: .denied
        case .notDetermined: .notAsked
        default: .allowed
        }
    }

    func requestPermission() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    func add(_ notification: DailyNotification) async throws {
        try await UNUserNotificationCenter.current().add(Self.request(for: notification))
    }

    func isPending(id: String) async -> Bool {
        await Self.pendingIDs().contains(id)
    }

    /// 予約そのものは別の処理に渡せないので、`id` だけを取り出す。
    nonisolated private static func pendingIDs() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    func remove(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    /// 時と分だけを指定し、毎日その時刻に出す。
    nonisolated static func request(for notification: DailyNotification) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        let time = DateComponents(hour: notification.time.hour, minute: notification.time.minute)
        return UNNotificationRequest(
            identifier: notification.id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true))
    }
}

/// 通知を押したときに、「今日」を開く。
@MainActor
final class ReminderResponder: NSObject, UNUserNotificationCenterDelegate {
    private let navigation: AppNavigation

    init(navigation: AppNavigation) {
        self.navigation = navigation
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in navigation.tab = .today }
        completionHandler()
    }
}
