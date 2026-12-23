import XCTest

final class LaunchUITests: XCTestCase {
    @MainActor
    func testShowsThreeTabsAndStartsWithToday() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "standard"]
        app.launch()
        XCTAssertTrue(app.navigationBars["今日の学習"].waitForExistence(timeout: 10))
        app.tabBars.buttons["記事"].tap()
        XCTAssertTrue(app.navigationBars["記事"].waitForExistence(timeout: 5))
        app.tabBars.buttons["用語"].tap()
        XCTAssertTrue(app.navigationBars["用語"].waitForExistence(timeout: 5))
        app.tabBars.buttons["今日"].tap()
        XCTAssertTrue(app.navigationBars["今日の学習"].waitForExistence(timeout: 5))
    }
}
