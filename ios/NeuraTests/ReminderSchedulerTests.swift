import Foundation
import NeuraCore
import Testing
import UserNotifications
@testable import Neura

/// 設定と予約の流れは `NeuraCore` のテストで確かめる。ここでは、iOS に渡す予約の中身を確かめる。
@MainActor
@Suite struct ReminderSchedulerTests {
    @Test func notificationRepeatsEveryDayAtTheTime() throws {
        let notification = DailyNotification(time: ReminderTime(hour: 7, minute: 5))
        let request = SystemNotificationCenter.request(for: notification)
        #expect(request.identifier == "daily-reminder")
        #expect(request.content.title == "Neura")
        #expect(request.content.body == "今日の用語と記事を確認しましょう")
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats)
        // 日付やタイムゾーンを指定すると、毎日その端末の時刻には出なくなる
        let parts = trigger.dateComponents
        #expect(parts.hour == 7 && parts.minute == 5)
        #expect(parts.day == nil && parts.weekday == nil && parts.timeZone == nil)
    }

    /// UI テストでは、iOS の許可の表示を出さず、設定は開き直しても残る。
    @Test func uiTestsUseTheirOwnSettingsAndNoPrompt() async {
        let fresh = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false)
        let kept = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: true)
        #expect(await fresh.makeReminder().enable(hour: 7, minute: 5))
        #expect(kept.makeReminder().isEnabled)
        let denied = UITestLaunch(scenario: .notificationsDenied, daysLater: 0, keepsData: false).makeReminder()
        #expect(!denied.isEnabled)
        #expect(await denied.enable(hour: 19, minute: 30) == false)
        #expect(denied.problem == .denied)
    }
}
