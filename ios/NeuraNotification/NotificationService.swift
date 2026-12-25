import Foundation
import NeuraCore
import UserNotifications

/// 届いた通知の見出しに、今日の用語を加える。今日の用語はアプリが選ぶので、送る側では分からない。
/// 用語がないときや、読めないときは、届いたままの通知を出す。
final class NotificationService: UNNotificationServiceExtension {
    override func didReceive(
        _ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        guard let name = Self.termName(), let content = request.content.mutableCopy() as? UNMutableNotificationContent
        else { return contentHandler(request.content) }
        content.subtitle = content.title
        content.title = "今日の用語：\(name)"
        contentHandler(content)
    }

    private static func termName() -> String? {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let folder = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: UpcomingTerms.groupID(bundleID: bundleID)),
              let terms = try? UpcomingTerms(folder: folder)
        else { return nil }
        return terms.name(on: DayKey(date: Date(), timeZone: .current))
    }
}
