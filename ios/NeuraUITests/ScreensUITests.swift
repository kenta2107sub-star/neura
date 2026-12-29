import XCTest

/// 主な画面の画像を残す。CI の結果から、見た目を目で確かめるため。
/// 一番大きな文字でも、学習に使うボタンを押せることも確かめる。
final class ScreensUITests: XCTestCase {
    private let largestText = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        // シミュレーターの設定なので、戻さないと後のテストも変わる
        await MainActor.run { XCUIDevice.shared.appearance = .light }
        try await super.tearDown()
    }

    @MainActor
    func testScreensInLightMode() throws {
        try captureAll(style: "ライト")
    }

    @MainActor
    func testScreensInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        try captureAll(style: "ダーク", isDark: true)
    }

    @MainActor
    func testScreensWithLargestText() throws {
        try captureAll(style: "最大の文字", textSize: largestText)
    }

    /// 長い用語名を、今日の用語、復習、用語の画面に出す。
    @MainActor
    func testLongNameWithLargestText() {
        let style = "最大の文字と長い用語名"
        var app = XCUIApplication.launch(scene: "longName", textSize: largestText)
        captureToday(in: app, style: style)
        app.learnTodaysTerm()
        captureTerms(in: app, style: style)

        app = XCUIApplication.launch(scene: "longName", daysLater: 1, keepsData: true, textSize: largestText)
        captureReview(in: app, style: style)
    }

    @MainActor
    func testCollectionInLightMode() throws {
        try captureCollection(style: "ライト59語")
    }

    @MainActor
    func testCollectionInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        try captureCollection(style: "ダーク59語", isDark: true)
    }

    // MARK: - 画面ごとの操作

    /// 59語がそろった場面。用語の画面は、開き方で時刻の色が変わらないかを見るため、2回撮る。
    @MainActor
    private func captureCollection(style: String, isDark: Bool = false) throws {
        let app = XCUIApplication.launch(scene: "collection")
        if isDark { try waitForDarkScreen(in: app) }
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        capture("今日", style: style, in: app)

        app.tab("用語").tap()
        XCTAssertTrue(app.descendants(matching: .any)["collected-count"].firstMatch.waitForExistence(timeout: uiTimeout))
        capture("用語の一覧", style: style, in: app)
        XCTAssertTrue(app.reveal(app.buttons["term-rag"]))
        capture("用語の一覧の途中", style: style, in: app)
        app.buttons["term-rag"].tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
        capture("用語の画面を最初に開く", style: style, in: app)
        app.goBack()

        app.tab("今日").tap()
        app.buttons["覚える"].tap()
        capture("覚えた瞬間", style: style, in: app)
        XCTAssertTrue(app.waitUntilGone(app.descendants(matching: .any)["learned-moment"].firstMatch))
        app.tab("用語").tap()
        app.buttons["term-rag"].tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
        capture("用語の画面を覚えた後に開く", style: style, in: app)

        app.tab("記事").tap()
        XCTAssertTrue(app.buttons["article-search"].waitForExistence(timeout: uiTimeout))
        app.drag(from: 0.8, to: 0.2)
        capture("記事の一覧の途中", style: style, in: app)

        app.tab("今日").tap()
        XCTAssertTrue(app.reveal(app.buttons["start-review"]))
        app.buttons["start-review"].tap()
        for number in 1...5 {
            XCTAssertTrue(app.buttons["めくる"].waitForExistence(timeout: uiTimeout))
            // 押し間違いを防ぐ時間が過ぎるのを待つ
            app.wait(seconds: 1)
            app.buttons["めくる"].tap()
            XCTAssertTrue(app.staticTexts["review-short"].waitForExistence(timeout: uiTimeout))
            // 1枚目は絵だけ、2枚目は表がある
            if number <= 2 { capture("復習の裏\(number)", style: style, in: app) } else { app.wait(seconds: 1) }
            app.buttons["覚えた"].tap()
        }
        XCTAssertTrue(app.staticTexts["今日の復習は終わりました"].waitForExistence(timeout: uiTimeout))
        capture("復習の終わり", style: style, in: app)
    }

    @MainActor
    private func captureAll(style: String, textSize: String? = nil, isDark: Bool = false) throws {
        var app = XCUIApplication.launch(scene: "standard", textSize: textSize)
        if isDark { try waitForDarkScreen(in: app) }
        captureToday(in: app, style: style)
        captureSettings(in: app, style: style)
        captureArticles(in: app, style: style)
        captureTerms(in: app, style: style)

        app = XCUIApplication.launch(scene: "review", textSize: textSize)
        captureReview(in: app, style: style)
    }

    /// 切り替えが効かないと、ライトの画像のまま成功してしまうので、画面の色で確かめる。
    @MainActor
    private func waitForDarkScreen(in app: XCUIApplication) throws {
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        if app.waitUntil(timeout: 10, { app.isScreenDark }) { return }
        // GitHub Actions の iOS 26 のシミュレーターは、ダークに切り替わらなかった。
        // アプリの不具合と分けるため、標準の「設定」アプリも明るいままかを見る
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let isSystemDark = settings.waitUntil(timeout: 10) { settings.isScreenDark }
        settings.terminate()
        if !isSystemDark { throw XCTSkip("シミュレーターがダークに切り替わらない（「設定」アプリも明るいまま）") }
        app.activate()
        XCTAssertTrue(app.waitUntil { app.isScreenDark }, "「設定」アプリはダークなのに、画面がダークにならない")
    }

    @MainActor
    private func captureToday(in app: XCUIApplication, style: String) {
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        capture("今日", style: style, in: app)
        XCTAssertTrue(app.reveal(app.buttons["覚える"]))
    }

    @MainActor
    private func captureSettings(in app: XCUIApplication, style: String) {
        app.buttons["設定"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: uiTimeout))
        capture("設定", style: style, in: app)
        app.buttons["閉じる"].tap()
        XCTAssertTrue(app.waitUntilGone(app.navigationBars["設定"]))
    }

    @MainActor
    private func captureArticles(in app: XCUIApplication, style: String) {
        app.tab("記事").tap()
        let row = app.buttons["article-https://example.com/articles/rag-manual-search"]
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        capture("記事の一覧", style: style, in: app)
        app.buttons["article-search"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout))
        capture("記事の検索", style: style, in: app)
        app.goBack()
        XCTAssertTrue(app.reveal(row))
        row.tap()
        XCTAssertTrue(app.staticTexts["article-title"].waitForExistence(timeout: uiTimeout))
        capture("記事の始まり", style: style, in: app)
        let progress = app.descendants(matching: .any)["reading-progress"].firstMatch
        for _ in 0..<30 where !progress.exists { app.drag(from: 0.7, to: 0.35) }
        XCTAssertTrue(progress.exists)
        capture("記事の本文の途中", style: style, in: app)
    }

    @MainActor
    private func captureTerms(in app: XCUIApplication, style: String) {
        app.tab("用語").tap()
        // 文字が大きいと、最初のカードしか見えていないことがある
        XCTAssertTrue(app.buttons["term-llm-slm"].waitForExistence(timeout: uiTimeout))
        capture("用語の一覧", style: style, in: app)
        let card = app.buttons["term-rag"]
        XCTAssertTrue(app.reveal(card))
        card.tap()
        XCTAssertTrue(app.staticTexts["term-title"].waitForExistence(timeout: uiTimeout))
        capture("用語の画面", style: style, in: app)
    }

    @MainActor
    private func captureReview(in app: XCUIApplication, style: String) {
        let start = app.buttons["start-review"]
        XCTAssertTrue(start.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.reveal(start))
        start.tap()
        XCTAssertTrue(app.staticTexts["review-term"].waitForExistence(timeout: uiTimeout))
        capture("復習の表", style: style, in: app)
        let turn = app.buttons["めくる"]
        XCTAssertTrue(turn.isHittable)
        turn.tap()
        XCTAssertTrue(app.staticTexts["review-short"].waitForExistence(timeout: uiTimeout))
        capture("復習の裏", style: style, in: app)
        for answer in ["忘れた", "あいまい", "覚えた"] {
            XCTAssertTrue(app.reveal(app.buttons[answer]), answer)
        }
    }

    @MainActor
    private func capture(_ screen: String, style: String, in app: XCUIApplication) {
        // 画面の切り替えやカードが裏返る動きが終わるのを待つ
        app.wait(seconds: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(style)、\(screen)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
