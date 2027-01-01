import Foundation
import NeuraCore
import UIKit
import UserNotifications

/// iOS の通知。宛先は `NoticeAppDelegate` に届くので、1つだけ作って共有する。
@MainActor
final class SystemNoticeCenter: NoticeCenter {
    static let shared = SystemNoticeCenter()

    var onAddress: (@MainActor (Data?) -> Void)?

    private init() {}

    func permission() async -> NoticePermission {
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

    func register() { UIApplication.shared.registerForRemoteNotifications() }
    func unregister() { UIApplication.shared.unregisterForRemoteNotifications() }

    func removeDailyReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["daily-reminder"])
    }
}

/// 宛先の結果を受け取る。SwiftUI には、代わりの受け取り方がない。
@MainActor
final class NoticeAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        SystemNoticeCenter.shared.onAddress?(deviceToken)
    }

    func application(
        _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error
    ) {
        SystemNoticeCenter.shared.onAddress?(nil)
    }
}

/// 通知を押したときに、「今日」を開いて更新する。
@MainActor
final class NoticeResponder: NSObject, UNUserNotificationCenterDelegate {
    private let navigation: AppNavigation

    init(navigation: AppNavigation) {
        self.navigation = navigation
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in navigation.openFromNotice() }
        completionHandler()
    }

    /// アプリを開いているときも、届いたことを出す。
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
