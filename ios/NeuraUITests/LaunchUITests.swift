import XCTest

final class LaunchUITests: XCTestCase {
    @MainActor
    func testShowsThreeTabsAndStartsWithToday() {
        let app = XCUIApplication.launch(scene: "standard")
        XCTAssertTrue(app.navigationBars["今日の学習"].waitForExistence(timeout: uiTimeout))
        app.tab("記事").tap()
        XCTAssertTrue(app.navigationBars["記事"].waitForExistence(timeout: uiTimeout))
        app.tab("用語").tap()
        XCTAssertTrue(app.navigationBars["用語"].waitForExistence(timeout: uiTimeout))
        app.tab("今日").tap()
        XCTAssertTrue(app.navigationBars["今日の学習"].waitForExistence(timeout: uiTimeout))
    }
}
