import NeuraCore
import XCTest
@testable import Neura

/// 設定の流れは `NeuraCore` のテストで確かめる。ここでは、アプリの側の用意を確かめる。
@MainActor
final class NoticeSettingsTests: XCTestCase {
    /// UI テストでは、iOS の許可の表示を出さず、設定は開き直しても残る。
    func testUITestsUseTheirOwnSettingsAndNoPrompt() async {
        let fresh = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false).makeNotice()
        let isEnabled = await fresh.enable()
        XCTAssertTrue(isEnabled)
        XCTAssertEqual(fresh.copyAddress(), String(repeating: "ab", count: 32))
        let kept = UITestLaunch(scenario: .standard, daysLater: 0, keepsData: true).makeNotice()
        XCTAssertTrue(kept.isEnabled)
        await kept.check()
        XCTAssertEqual(kept.addressState, .copied)

        let denied = UITestLaunch(scenario: .notificationsDenied, daysLater: 0, keepsData: false).makeNotice()
        let isDeniedEnabled = await denied.enable()
        XCTAssertFalse(isDeniedEnabled)
        XCTAssertEqual(denied.problem, .denied)
    }

    func testOpeningFromANoticeShowsToday() {
        let navigation = AppNavigation()
        navigation.tab = .terms
        navigation.openFromNotice()
        XCTAssertEqual(navigation.tab, .today)
        XCTAssertEqual(navigation.noticeCount, 1)
    }

    /// 通知の拡張機能がアプリに入っていること。入っていないと、用語が通知に載らない。
    func testAppContainsTheNotificationExtension() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: plugIns.appendingPathComponent("NeuraNotification.appex")))
        let appID = try XCTUnwrap(Bundle.main.bundleIdentifier)
        XCTAssertEqual(bundle.bundleIdentifier, "\(appID).Notification")
        let info = try XCTUnwrap(bundle.infoDictionary?["NSExtension"] as? [String: Any])
        XCTAssertEqual(info["NSExtensionPointIdentifier"] as? String, "com.apple.usernotifications.service")
        XCTAssertEqual(info["NSExtensionPrincipalClass"] as? String, "NeuraNotification.NotificationService")
    }
}
