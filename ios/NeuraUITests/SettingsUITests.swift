import XCTest

final class SettingsUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testReminderStaysOnAfterRelaunch() {
        var app = openSettings(XCUIApplication.launch(scene: "standard"))
        let reminder = app.switches["reminder-switch"].firstMatch
        XCTAssertEqual(reminder.value as? String, "0")
        app.toggle(reminder)
        XCTAssertTrue(app.waitUntil { reminder.value as? String == "1" })
        XCTAssertFalse(app.buttons["iOS の設定を開く"].exists)

        app = openSettings(XCUIApplication.launch(scene: "standard", keepsData: true))
        XCTAssertTrue(app.waitUntil { app.switches["reminder-switch"].firstMatch.value as? String == "1" })
    }

    @MainActor
    func testDeniedPermissionTurnsOffAndShowsSettingsLink() {
        let app = openSettings(XCUIApplication.launch(scene: "notificationsDenied"))
        let reminder = app.switches["reminder-switch"].firstMatch
        app.toggle(reminder)
        XCTAssertTrue(app.buttons["iOS の設定を開く"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { reminder.value as? String == "0" })
    }

    @MainActor
    func testUpdateNowShowsItsResult() {
        var app = openSettings(XCUIApplication.launch(scene: "standard"))
        app.buttons["今すぐ更新"].tap()
        XCTAssertTrue(app.staticTexts["update-result"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["update-result"].label, "更新しました")
        app.buttons["閉じる"].tap()
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))

        app = openSettings(XCUIApplication.launch(scene: "offline", keepsData: true))
        app.buttons["今すぐ更新"].tap()
        XCTAssertTrue(app.staticTexts["update-result"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["update-result"].label, "更新できませんでした")
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) -> XCUIApplication {
        // 内容の読み込みが終わってから開く
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        app.buttons["設定"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: uiTimeout))
        return app
    }
}

@MainActor
private extension XCUIApplication {
    /// 一覧の行にあるスイッチは、行の真ん中を押しても切り替わらないことがある。
    func toggle(_ row: XCUIElement) {
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        let inner = row.switches.firstMatch
        (inner.exists ? inner : row).tap()
    }
}
