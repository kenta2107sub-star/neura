import XCTest

final class TermsUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testSearchByAliasFindsTerm() {
        let app = openTerms()
        XCTAssertEqual(collected(in: app), "集まったカード 0枚 / 3枚")
        app.buttons["term-search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout))
        field.tap()
        field.typeText("検索拡張生成")
        XCTAssertTrue(app.waitUntilGone(app.buttons["term-moe"]))
        XCTAssertTrue(app.buttons["term-rag"].exists)
        field.typeText("zzzz")
        XCTAssertTrue(app.staticTexts["見つかりませんでした"].waitForExistence(timeout: uiTimeout))
    }

    @MainActor
    func testDetailShowsSectionsInOrder() {
        let app = openTerms()
        open("rag", in: app)
        XCTAssertTrue(app.staticTexts["AIが出典をもとに作成"].exists)
        var previous: XCUIElement?
        // 下にだけ動かして探すので、前の見出しより上にあるものは見つからない
        for title in ["使われる場面", "AIが考えた例", "関連する用語", "この用語が出た記事", "出典"] {
            let element = app.staticTexts[title]
            XCTAssertTrue(app.reveal(element), title)
            if let previous, previous.exists {
                XCTAssertLessThan(previous.frame.minY, element.frame.minY, title)
            }
            previous = element
        }
    }

    /// 解説は、たたんだ中ですべて読める。
    @MainActor
    func testReadMoreOpensExplanation() {
        let app = openTerms()
        open("rag", in: app)
        XCTAssertTrue(app.staticTexts["term-brief"].exists)
        let more = app.buttons["read-more"]
        XCTAssertTrue(app.reveal(more))
        XCTAssertEqual(more.value as? String, "閉じています")
        more.tap()
        XCTAssertTrue(app.waitUntil { more.value as? String == "開いています" })
    }

    /// 時刻の色は、iOS が後ろの明るさを見て決める。明るい「今日」の後に開いても、白で出る。
    @MainActor
    func testClockIsWhiteOnThePicture() {
        let app = XCUIApplication.launch(scene: "standard")
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        for id in ["rag", "llm-slm"] {
            app.tab("今日").tap()
            app.wait(seconds: 1)
            app.tab("用語").tap()
            open(id, in: app)
            XCTAssertTrue(app.waitUntil { app.isClockWhite }, id)
            app.goBack()
            XCTAssertTrue(app.waitUntilGone(app.staticTexts["term-title"]))
        }
    }

    @MainActor
    func testFieldRingMovesToItsCards() {
        let app = openTerms()
        let ring = app.buttons["field-基礎"]
        XCTAssertEqual(ring.label, "AIの基礎、2枚のうち0枚")
        ring.tap()
        XCTAssertTrue(app.buttons["term-llm-slm"].isHittable)
    }

    @MainActor
    func testComparisonShowsTable() {
        let app = openTerms()
        open("llm-slm", in: app)
        XCTAssertTrue(app.reveal(app.staticTexts["項目"]))
        XCTAssertTrue(app.staticTexts["選ぶときの目安"].exists)
        // 読み上げでは、1行が1つにまとまる
        let row = "項目: 大きさ、LLM: 大きい、SLM: 小さい、選ぶときの目安: 難しい仕事には LLM、決まった仕事には SLM が向く"
        XCTAssertTrue(app.descendants(matching: .any)[row].firstMatch.exists)
    }

    @MainActor
    func testAddAndRemoveFromReviewUpdatesStatus() {
        let app = openTerms()
        let row = app.buttons["term-rag"]
        XCTAssertTrue(row.label.contains("未学習"))
        XCTAssertEqual(collected(in: app), "集まったカード 0枚 / 3枚")
        open("rag", in: app)
        let add = app.buttons["add-to-review"]
        XCTAssertTrue(app.reveal(add))
        add.tap()
        // 固定の日付は 12月23日
        XCTAssertTrue(app.staticTexts["次の復習：12月24日(木)"].waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { row.label.contains("復習中") })
        XCTAssertEqual(collected(in: app), "集まったカード 1枚 / 3枚")

        open("rag", in: app)
        let remove = app.buttons["remove-from-review"]
        XCTAssertTrue(app.reveal(remove))
        remove.tap()
        let confirm = app.buttons["外す"]
        XCTAssertTrue(confirm.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.staticTexts["次の復習：12月24日(木)"].exists, "確かめる前に外さない")
        confirm.tap()
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { row.label.contains("未学習") })
        XCTAssertEqual(collected(in: app), "集まったカード 0枚 / 3枚")
    }

    @MainActor
    func testArticleTermLinksToItsArticle() {
        let app = openTerms()
        open("moe", in: app)
        XCTAssertTrue(app.reveal(app.staticTexts["この用語が出た記事"]))
        XCTAssertFalse(app.staticTexts["関連する用語"].exists)
        XCTAssertTrue(app.reveal(app.staticTexts["この用語を見つけた記事"]))
        // 同じ記事が「この用語が出た記事」にもある。調べ終わって数が決まってから、後のほうを押す
        XCTAssertTrue(app.waitUntilGone(app.staticTexts["記事を調べています"]))
        let articles = app.buttons.matching(identifier: "article-https://example.com/articles/moe-paper")
        let article = articles.element(boundBy: articles.count - 1)
        XCTAssertTrue(app.reveal(article))
        article.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
    }

    @MainActor
    func testEmptyGlossaryShowsMessage() {
        let app = XCUIApplication.launch(scene: "emptyGlossary")
        app.tab("用語").tap()
        XCTAssertTrue(app.staticTexts["用語はまだありません"].waitForExistence(timeout: uiTimeout))
        app.tab("記事").tap()
        let article = app.buttons["article-https://example.com/articles/rag-manual-search"]
        XCTAssertTrue(article.waitForExistence(timeout: uiTimeout))
        article.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
    }

    @MainActor
    func testFailedTermsShowHowToRetry() {
        let app = XCUIApplication.launch(scene: "failedTerms")
        app.tab("用語").tap()
        let message = app.staticTexts["用語を取得できませんでした。引き下げて更新してください"]
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout))
        let notice = app.descendants(matching: .any)["update-failure"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(notice.label.contains("更新できなかった内容があります"))
    }

    @MainActor
    func testFirstLaunchOfflineShowsRetry() {
        let app = XCUIApplication.launch(scene: "offline")
        app.tab("用語").tap()
        XCTAssertTrue(app.staticTexts["通信できる場所で更新してください"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.buttons["再試行"].exists)
    }

    @MainActor
    private func collected(in app: XCUIApplication) -> String {
        app.descendants(matching: .any)["collected-count"].firstMatch.label
    }

    @MainActor
    private func openTerms() -> XCUIApplication {
        let app = XCUIApplication.launch(scene: "standard")
        app.tab("用語").tap()
        XCTAssertTrue(app.buttons["term-rag"].waitForExistence(timeout: uiTimeout))
        return app
    }

    @MainActor
    private func open(_ termID: String, in app: XCUIApplication) {
        let row = app.buttons["term-\(termID)"]
        XCTAssertTrue(app.reveal(row))
        row.tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
    }
}
