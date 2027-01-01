import XCTest

final class ReviewUITests: XCTestCase {
    private let finished = "今日の復習は終わりました"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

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

    /// 次の用語の「めくる」が同じ場所に出る。続けて押しても、答えを見せない。
    @MainActor
    func testDoubleTapOnAnswerDoesNotRevealNextTerm() {
        let app = openReview()
        app.buttons["めくる"].tap()
        XCTAssertTrue(app.buttons["覚えた"].waitForExistence(timeout: uiTimeout))
        app.wait(seconds: 0.5)
        app.buttons["覚えた"].doubleTap()
        XCTAssertTrue(app.waitUntil { app.staticTexts["review-progress"].label == "3語のうち2語目" })
        app.wait(seconds: 1)
        XCTAssertEqual(app.staticTexts["review-progress"].label, "3語のうち2語目")
        XCTAssertFalse(app.staticTexts["review-short"].exists)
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
        XCTAssertTrue(app.navigationBars["今日"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { app.reviewFinished.label.contains(self.finished) })
        XCTAssertFalse(app.buttons["start-review"].exists)
    }

    // MARK: - 操作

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
