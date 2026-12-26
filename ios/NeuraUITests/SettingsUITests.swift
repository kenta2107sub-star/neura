import XCTest

final class SettingsUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testNoticeStaysOnAndRemembersTheCopiedAddress() {
        var app = openSettings(XCUIApplication.launch(scene: "standard"))
        let notice = app.switches["notice-switch"].firstMatch
        XCTAssertEqual(notice.value as? String, "0")
        app.toggle(notice)
        XCTAssertTrue(app.waitUntil { notice.value as? String == "1" })
        XCTAssertFalse(app.buttons["iOS の設定を開く"].exists)
        let state = app.staticTexts["notice-address-state"]
        XCTAssertTrue(state.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(state.label.hasPrefix("コピーして GitHub に登録すると"))
        app.buttons["copy-notice-address"].tap()
        XCTAssertTrue(app.waitUntil { state.label.hasPrefix("コピーしました") })

        app = openSettings(XCUIApplication.launch(scene: "standard", keepsData: true))
        XCTAssertTrue(app.waitUntil { app.switches["notice-switch"].firstMatch.value as? String == "1" })
        XCTAssertTrue(app.waitUntil { app.staticTexts["notice-address-state"].label.hasPrefix("コピーしました") })
    }

    @MainActor
    func testDeniedPermissionTurnsOffAndShowsSettingsLink() {
        let app = openSettings(XCUIApplication.launch(scene: "notificationsDenied"))
        let notice = app.switches["notice-switch"].firstMatch
        app.toggle(notice)
        XCTAssertTrue(app.buttons["iOS の設定を開く"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { notice.value as? String == "0" })
    }

    @MainActor
    func testLicenseIsShown() {
        let app = openSettings(XCUIApplication.launch(scene: "standard"))
        let link = app.buttons["open-license"]
        XCTAssertTrue(app.reveal(link))
        link.tap()
        XCTAssertTrue(app.navigationBars["絵の著作権"].waitForExistence(timeout: uiTimeout))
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
