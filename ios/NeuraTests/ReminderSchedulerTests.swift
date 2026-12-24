import NeuraCore
import UserNotifications
import XCTest
@testable import Neura

/// 設定と予約の流れは `NeuraCore` のテストで確かめる。ここでは、iOS に渡す予約の中身を確かめる。
@MainActor
final class ReminderSchedulerTests: XCTestCase {
    func testNotificationRepeatsEveryDayAtTheTime() throws {
        let notification = DailyNotification(time: ReminderTime(hour: 7, minute: 5))
        let request = SystemNotificationCenter.request(for: notification)
        XCTAssertEqual(request.identifier, "daily-reminder")
        XCTAssertEqual(request.content.title, "Neura")
        XCTAssertEqual(request.content.body, "今日の用語と記事を確認しましょう")
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        // 日付やタイムゾーンを指定すると、毎日その端末の時刻には出なくなる
        let parts = trigger.dateComponents
        XCTAssertEqual(parts.hour, 7)
        XCTAssertEqual(parts.minute, 5)
        XCTAssertNil(parts.day)
        XCTAssertNil(parts.weekday)
        XCTAssertNil(parts.timeZone)
    }

    /// UI テストでは、iOS の許可の表示を出さず、設定は開き直しても残る。
    func testUITestsUseTheirOwnSettingsAndNoPrompt() async {
        let fresh = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false)
        let kept = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: true)
        let isEnabled = await fresh.makeReminder().enable(hour: 7, minute: 5)
        XCTAssertTrue(isEnabled)
        XCTAssertTrue(kept.makeReminder().isEnabled)
        let denied = UITestLaunch(scenario: .notificationsDenied, daysLater: 0, keepsData: false).makeReminder()
        XCTAssertFalse(denied.isEnabled)
        let isDeniedEnabled = await denied.enable(hour: 19, minute: 30)
        XCTAssertFalse(isDeniedEnabled)
        XCTAssertEqual(denied.problem, .denied)
    }
}
