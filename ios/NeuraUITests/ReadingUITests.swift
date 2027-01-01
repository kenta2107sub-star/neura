import XCTest

/// 記事の本文を続けて読む画面。
final class ReadingUITests: XCTestCase {
    private let ragArticle = "article-https://example.com/articles/rag-manual-search"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testReadingShowsChaptersAndProgress() {
        let app = openRagArticle()
        let progress = app.element("reading-progress")
        XCTAssertFalse(progress.exists)
        let chapter = app.element("chapter-1")
        XCTAssertTrue(app.reveal(chapter))
        XCTAssertEqual(chapter.label, "1章、背景")

        for _ in 0..<10 where !progress.exists { app.swipeUp() }
        XCTAssertTrue(progress.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(progress.label.hasPrefix("4章のうち"), progress.label)

        // 本文の前に戻ると消える
        for _ in 0..<10 where progress.exists { app.swipeDown() }
        XCTAssertTrue(app.waitUntilGone(progress))
    }

    @MainActor
    func testTermInBodyOpensCardAndReturnsToReading() {
        let app = openRagArticle()
        let paragraph = app.element(
            "RAG は、質問に近い部分を文書から探し、それをもとに答えを作ります。今回は次の順に進めました。")
        XCTAssertTrue(app.reveal(paragraph))
        tapTerm(at: paragraph, in: app)
        XCTAssertTrue(app.staticTexts["term-peek"].waitForExistence(timeout: uiTimeout))
        app.buttons["閉じて続きを読む"].tap()
        XCTAssertTrue(app.waitUntilGone(app.staticTexts["term-peek"]))
        XCTAssertTrue(paragraph.isHittable)

        tapTerm(at: paragraph, in: app)
        XCTAssertTrue(app.buttons["解説を読む"].waitForExistence(timeout: uiTimeout))
        app.buttons["解説を読む"].tap()
        XCTAssertTrue(app.navigationBars["RAG"].waitForExistence(timeout: uiTimeout))
        // シートから進んだ画面でも、続けて次の画面へ進める
        let article = app.buttons[ragArticle].firstMatch
        XCTAssertTrue(app.reveal(article))
        article.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(app.navigationBars["RAG"].waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(paragraph.waitForExistence(timeout: uiTimeout))
    }

    /// 段落の先頭にある用語を押す。文章の中のリンクは、iOS の版によって部品として見つからない。
    @MainActor
    private func tapTerm(at paragraph: XCUIElement, in app: XCUIApplication) {
        // 読んでいる章を示す帯（高さ 44 pt）に隠れていると、帯を押してしまう
        let top = app.navigationBars.firstMatch.frame.maxY + 44
        for _ in 0..<5 where paragraph.frame.minY < top { app.drag(from: 0.4, to: 0.6) }
        XCTAssertGreaterThanOrEqual(paragraph.frame.minY, top)
        let link = app.links["RAG"].firstMatch
        if link.exists, link.isHittable {
            link.tap()
        } else {
            paragraph.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                .withOffset(CGVector(dx: 15, dy: 12)).tap()
        }
    }

    @MainActor
    private func openRagArticle() -> XCUIApplication {
        let app = XCUIApplication.launch(scene: "standard")
        app.tab("記事").tap()
        let row = app.buttons[ragArticle]
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        row.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        return app
    }
}

@MainActor
private extension XCUIApplication {
    /// 種類が決まらない部品。
    func element(_ name: String) -> XCUIElement {
        descendants(matching: .any)[name].firstMatch
    }
}
