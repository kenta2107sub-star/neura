import XCTest

final class ArticlesUITests: XCTestCase {
    private let ragArticle = "article-https://example.com/articles/rag-manual-search"
    private let ossArticle = "article-https://example.com/articles/example-agent"
    private let paper = "article-https://example.com/articles/moe-paper"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testFilterSearchAndFavorite() {
        let app = openSearch()
        app.chip("活用事例").tap()
        XCTAssertTrue(app.waitUntilGone(app.buttons[paper]))
        XCTAssertTrue(app.buttons[ragArticle].exists)
        XCTAssertTrue(app.chip("活用事例").isSelected)

        app.chip("すべて").tap()
        XCTAssertTrue(app.buttons[paper].waitForExistence(timeout: uiTimeout))
        app.search("RAG")
        XCTAssertTrue(app.waitUntilGone(app.buttons[paper]))
        XCTAssertTrue(app.buttons[ragArticle].exists)

        app.chip("お気に入り").tap()
        XCTAssertTrue(app.staticTexts["見つかりませんでした"].waitForExistence(timeout: uiTimeout))

        app.chip("活用事例").tap()
        XCTAssertTrue(app.buttons[ragArticle].waitForExistence(timeout: uiTimeout))
        app.buttons[ragArticle].tap()
        // お気に入りは、記事の画面で付ける
        let favorite = app.buttons["favorite-https://example.com/articles/rag-manual-search"]
        XCTAssertTrue(favorite.waitForExistence(timeout: uiTimeout))
        favorite.tap()
        XCTAssertTrue(app.waitUntil { favorite.label == "お気に入りから外す" })
        app.goBack()
        XCTAssertTrue(app.chip("お気に入り").waitForExistence(timeout: uiTimeout))
        app.chip("お気に入り").tap()
        XCTAssertTrue(app.buttons[ragArticle].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.buttons[ragArticle].label.contains("お気に入り"))
    }

    @MainActor
    func testOpeningArticleMarksItRead() {
        let app = openArticles()
        let row = app.buttons[ragArticle]
        XCTAssertFalse(row.label.contains("既読"))
        row.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        app.goBack()
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { row.label.contains("既読") })
    }

    @MainActor
    func testArticleWithoutBodyShowsMessageAndLink() {
        let app = openArticles()
        app.revealInRow(app.buttons[paper], from: app.buttons[ossArticle]).tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.reveal(app.staticTexts["この記事には本文がありません"]))
        XCTAssertTrue(app.reveal(app.buttons["open-original"]))
    }

    @MainActor
    func testOssGuideShowsUnknownLicenseAndCopies() {
        let app = openArticles()
        XCTAssertTrue(app.reveal(app.buttons[ossArticle]))
        app.buttons[ossArticle].tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        let copy = app.buttons["copy-install-0"]
        XCTAssertTrue(app.reveal(copy))
        XCTAssertEqual(copy.label, "コピー")
        copy.tap()
        // 貼り付けの許可を求める表示が出るため、コピーした中身までは確かめない
        XCTAssertTrue(app.waitUntil { copy.label == "コピーしました" })
        XCTAssertTrue(app.reveal(app.staticTexts["ライセンス未確認"]))
    }

    @MainActor
    func testTermInArticleOpensTerm() {
        let app = openArticles()
        app.buttons[ragArticle].tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        let term = app.buttons["term-rag"]
        XCTAssertTrue(app.reveal(term))
        term.tap()
        XCTAssertTrue(app.navigationBars["RAG"].waitForExistence(timeout: uiTimeout))
    }

    /// 21万字の本文。固まらずに開けることを確かめる。
    /// 3秒以内に開くことは実機で確かめる。シミュレーターの Debug 版は遅く、Mac の混み具合でも変わるため。
    @MainActor
    func testVeryLongArticleOpensWithoutFreezing() {
        let app = openArticles(scene: "longArticle")
        let row = app.buttons["article-https://example.com/articles/very-long"]
        XCTAssertTrue(app.reveal(row))
        // `tap()` は画面の処理が終わるまで待つので、固まった時間も数えられるように先に始める
        let start = Date()
        row.tap()
        // `waitForExistence` は約1秒おきにしか調べないので、短い間隔で調べる
        XCTAssertTrue(app.waitUntil { app.staticTexts["長い本文の先頭です。"].exists })
        XCTAssertLessThan(Date().timeIntervalSince(start), 6)
        // 表示した後も、すぐに操作できる
        app.swipeUp()
        app.goBack()
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        XCTAssertLessThan(Date().timeIntervalSince(start), 15)
    }

    @MainActor
    func testEmptySearchShowsMessage() {
        let app = openSearch()
        app.search("zzzz")
        XCTAssertTrue(app.staticTexts["見つかりませんでした"].waitForExistence(timeout: uiTimeout))
    }

    @MainActor
    func testFirstLaunchOfflineShowsRetry() {
        let app = XCUIApplication.launch(scene: "offline")
        app.tab("記事").tap()
        XCTAssertTrue(app.staticTexts["通信できる場所で更新してください"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.buttons["再試行"].exists)
    }

    @MainActor
    private func openArticles(scene: String = "standard") -> XCUIApplication {
        let app = XCUIApplication.launch(scene: scene)
        app.tab("記事").tap()
        XCTAssertTrue(app.buttons[ragArticle].waitForExistence(timeout: uiTimeout))
        return app
    }

    @MainActor
    private func openSearch() -> XCUIApplication {
        let app = openArticles()
        app.buttons["article-search"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.buttons[ragArticle].waitForExistence(timeout: uiTimeout))
        return app
    }
}

@MainActor
private extension XCUIApplication {
    /// 絞り込みのボタン。横に並びきらないものは、画面に入るまで動かす。
    func chip(_ name: String) -> XCUIElement {
        let chip = buttons["filter-\(name)"]
        let middle = showsWhole(buttons["filter-研究"]) ? buttons["filter-研究"] : buttons["filter-ツール"]
        for _ in 0..<3 where chip.exists && !showsWhole(chip) && showsWhole(middle) {
            if chip.frame.midX > frame.midX { middle.swipeLeft() } else { middle.swipeRight() }
        }
        return chip
    }

    /// 横に並ぶ記事を、画面に入るまで動かす。`start` は、最初から見えている記事。
    func revealInRow(_ element: XCUIElement, from start: XCUIElement) -> XCUIElement {
        XCTAssertTrue(reveal(start))
        for _ in 0..<3 where element.exists && !showsWhole(element) {
            let y = start.frame.minY + 40
            let from = coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.width * 0.8, dy: y))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: -frame.width * 0.5, dy: 0)))
        }
        return element
    }

    /// 横の全体が画面に入っているか。画面の外の部品に `isHittable` を使うと、Xcode 15.2 ではテストが失敗する。
    private func showsWhole(_ element: XCUIElement) -> Bool {
        element.frame.minX >= frame.minX && element.frame.maxX <= frame.maxX
    }

    func search(_ text: String) {
        let field = searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout))
        field.tap()
        field.typeText(text)
    }
}
