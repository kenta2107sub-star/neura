import XCTest

final class TodayUITests: XCTestCase {
    private let finished = "今日の復習は終わりました"
    private let nothingAdded = "復習する用語はまだありません"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - 今日の用語

    @MainActor
    func testLearnTodaysTermThenReviewNextDay() {
        var app = openToday(scene: "standard")
        XCTAssertTrue(app.staticTexts[nothingAdded].exists)
        XCTAssertTrue(app.staticTexts["AIが出典をもとに作成"].exists)
        app.buttons["覚える"].tap()
        XCTAssertTrue(app.staticTexts["明日から復習に出ます"].waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(app.buttons["もう知っている"].exists)
        XCTAssertTrue(app.staticTexts[finished].exists)
        XCTAssertTrue(app.staticTexts["次の復習：12月24日(木)"].exists)

        app = XCUIApplication.launch(scene: "standard", daysLater: 1, keepsData: true)
        let start = app.buttons["start-review"]
        XCTAssertTrue(start.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(start.label.contains("1語"))
        start.tap()
        let name = app.staticTexts["review-term"]
        XCTAssertTrue(name.waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(name.label, "RAG")
    }

    @MainActor
    func testKnownTermIsNotReviewed() {
        var app = openToday(scene: "standard")
        app.buttons["もう知っている"].tap()
        XCTAssertTrue(app.staticTexts["復習には出しません"].waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(app.buttons["覚える"].exists)

        app = XCUIApplication.launch(scene: "standard", daysLater: 1, keepsData: true)
        XCTAssertTrue(app.staticTexts[nothingAdded].waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(app.buttons["start-review"].exists)
    }

    @MainActor
    func testExplanationOpensAfterChoosing() {
        let app = openToday(scene: "standard")
        app.buttons["覚える"].tap()
        XCTAssertTrue(app.staticTexts["明日から復習に出ます"].waitForExistence(timeout: uiTimeout))
        app.buttons["today-term-detail"].tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["term-title"].label, "RAG")
    }

    // MARK: - 記事と更新

    @MainActor
    func testTodaysArticlesAreShown() {
        let app = openToday(scene: "standard")
        XCTAssertTrue(app.reveal(app.buttons["article-https://example.com/articles/rag-manual-search"]))
        XCTAssertFalse(app.staticTexts["今日の記事はまだありません"].exists)
    }

    @MainActor
    func testTodayWithoutDeliveryShowsLatestWithDate() {
        let app = XCUIApplication.launch(scene: "standard", daysLater: 1)
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.reveal(app.staticTexts["今日の記事はまだありません"]))
        XCTAssertTrue(app.reveal(app.staticTexts["最新の配信：12月23日(水)"]))
        XCTAssertTrue(app.reveal(app.buttons["article-https://example.com/articles/rag-manual-search"]))
    }

    @MainActor
    func testFirstLaunchOfflineShowsRetry() {
        let app = XCUIApplication.launch(scene: "offline")
        XCTAssertTrue(app.staticTexts["通信できる場所で更新してください"].waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(app.staticTexts["新しい用語はありません"].exists)
        app.buttons["再試行"].tap()
        XCTAssertTrue(app.staticTexts["通信できる場所で更新してください"].waitForExistence(timeout: uiTimeout))
    }

    @MainActor
    func testUpdateFailureKeepsContentAndShowsLastUpdated() {
        _ = openToday(scene: "standard")
        // 前の日に保存した内容があり、通信できない
        let app = XCUIApplication.launch(scene: "offline", daysLater: 1, keepsData: true)
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        let notice = app.descendants(matching: .any)["update-failure"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(notice.label.contains("更新できませんでした"))
        XCTAssertTrue(notice.label.contains("最終更新：12月23日(水) 12:00"))
        XCTAssertFalse(app.buttons["再試行"].exists)
    }

    // MARK: - 操作

    @MainActor
    private func openToday(scene: String) -> XCUIApplication {
        let app = XCUIApplication.launch(scene: scene)
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        return app
    }
}
