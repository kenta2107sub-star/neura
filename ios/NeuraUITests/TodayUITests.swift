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

    // MARK: - 復習

    @MainActor
    func testCardShowsOnlyTheNameUntilRevealed() {
        let app = openReview()
        // 3語の期限は同じなので、ID の順に出る
        XCTAssertEqual(app.staticTexts["review-term"].label, "LLM と SLM の違い")
        XCTAssertFalse(app.staticTexts["review-short"].exists)
        XCTAssertFalse(app.buttons["覚えた"].exists)
        XCTAssertFalse(app.staticTexts["項目"].exists)
        XCTAssertFalse(app.staticTexts["AIが出典をもとに作成"].exists)

        app.buttons["めくる"].tap()
        XCTAssertTrue(app.staticTexts["review-short"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.staticTexts["項目"].exists)
        XCTAssertTrue(app.staticTexts["AIが出典をもとに作成"].exists)
        // 表の用語名は、裏を出した後は見つからない
        XCTAssertEqual(app.staticTexts.matching(identifier: "review-term").count, 1)
        XCTAssertFalse(app.buttons["めくる"].exists)
        for answer in ["忘れた", "あいまい", "覚えた"] {
            XCTAssertTrue(app.buttons[answer].isHittable, answer)
        }

        // 解説を読んで戻っても、同じ用語の答えが出ている
        let detail = app.buttons["review-term-detail"]
        XCTAssertTrue(app.reveal(detail))
        detail.tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(app.staticTexts["review-short"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["review-term"].label, "LLM と SLM の違い")
    }

    /// 「めくる」と「覚えた」は同じ場所に出る。続けて押しても、答えたことにしない。
    @MainActor
    func testDoubleTapOnRevealDoesNotAnswer() {
        let app = openReview()
        app.buttons["めくる"].doubleTap()
        XCTAssertTrue(app.staticTexts["review-short"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["review-progress"].label, "3語のうち1語目")
    }

    @MainActor
    func testReviewResumesAfterRelaunch() {
        var app = openReview()
        XCTAssertEqual(app.staticTexts["review-progress"].label, "3語のうち1語目")
        answer("覚えた", in: app)
        XCTAssertTrue(app.waitUntil { app.staticTexts["review-progress"].label == "3語のうち2語目" })
        let next = app.staticTexts["review-term"].label

        app = XCUIApplication.launch(scene: "review", keepsData: true)
        let start = app.buttons["start-review"]
        XCTAssertTrue(start.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(start.label.contains("2語"))
        start.tap()
        XCTAssertTrue(app.staticTexts["review-term"].waitForExistence(timeout: uiTimeout))
        XCTAssertEqual(app.staticTexts["review-term"].label, next)
        XCTAssertEqual(app.staticTexts["review-progress"].label, "3語のうち2語目")
    }

    @MainActor
    func testFinishedReviewShowsNextDate() {
        let app = openReview()
        for (number, choice) in ["覚えた", "あいまい", "覚えた"].enumerated() {
            XCTAssertTrue(app.waitUntil {
                app.staticTexts["review-progress"].label == "3語のうち\(number + 1)語目"
            })
            answer(choice, in: app)
        }
        XCTAssertTrue(app.staticTexts[finished].waitForExistence(timeout: uiTimeout))
        // 「あいまい」と答えた用語が、一番早く出る
        XCTAssertTrue(app.staticTexts["次の復習：12月24日(木)"].exists)
        app.buttons["「今日」に戻る"].tap()
        XCTAssertTrue(app.navigationBars["今日の学習"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.staticTexts[finished].exists)
        XCTAssertFalse(app.buttons["start-review"].exists)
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

    /// 3語の復習がある日に、復習の画面を開く。
    @MainActor
    private func openReview() -> XCUIApplication {
        let app = XCUIApplication.launch(scene: "review")
        let start = app.buttons["start-review"]
        XCTAssertTrue(start.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(start.label.contains("3語"))
        XCTAssertTrue(app.staticTexts["新しい用語はありません"].exists)
        start.tap()
        XCTAssertTrue(app.staticTexts["review-term"].waitForExistence(timeout: uiTimeout))
        return app
    }

    @MainActor
    private func answer(_ choice: String, in app: XCUIApplication) {
        // 前の操作から0.4秒の間は、続けて押したとみなして受け付けない
        app.wait(seconds: 0.5)
        app.buttons["めくる"].tap()
        XCTAssertTrue(app.buttons[choice].waitForExistence(timeout: uiTimeout))
        app.wait(seconds: 0.5)
        app.buttons[choice].tap()
    }
}
