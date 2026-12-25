import Foundation
import NeuraCore
import UserNotifications

/// 届いた通知に、今日の用語と一言の説明を加える。今日の用語はアプリが選ぶので、送る側では分からない。
/// 用語がないときや、読めないときは、届いたままの通知を出す。
final class NotificationService: UNNotificationServiceExtension {
    override func didReceive(
        _ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent,
              let notice = Self.upcomingTerms()?.notice(
                addingTo: content.title, body: content.body, on: DayKey(date: Date(), timeZone: .current))
        else { return contentHandler(request.content) }
        content.title = notice.title
        content.body = notice.body
        contentHandler(content)
    }

    private static func upcomingTerms() -> UpcomingTerms? {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let folder = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: UpcomingTerms.groupID(bundleID: bundleID))
        else { return nil }
        return try? UpcomingTerms(folder: folder)
    }
}
