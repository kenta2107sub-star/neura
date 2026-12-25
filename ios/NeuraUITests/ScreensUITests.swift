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
    func testScreensInLightMode() {
        captureAll(style: "ライト")
    }

    @MainActor
    func testScreensInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        captureAll(style: "ダーク", isDark: true)
    }

    @MainActor
    func testScreensWithLargestText() {
        captureAll(style: "最大の文字", textSize: largestText)
    }

    /// 長い用語名を、今日の用語、復習、用語の画面に出す。
    @MainActor
    func testLongNameWithLargestText() {
        let style = "最大の文字と長い用語名"
        var app = XCUIApplication.launch(scene: "longName", textSize: largestText)
        captureToday(in: app, style: style)
        app.buttons["覚える"].tap()
        XCTAssertTrue(app.staticTexts["明日から復習に出ます"].waitForExistence(timeout: uiTimeout))
        captureTerms(in: app, style: style)

        app = XCUIApplication.launch(scene: "longName", daysLater: 1, keepsData: true, textSize: largestText)
        captureReview(in: app, style: style)
    }

    // MARK: - 画面ごとの操作

    @MainActor
    private func captureAll(style: String, textSize: String? = nil, isDark: Bool = false) {
        var app = XCUIApplication.launch(scene: "standard", textSize: textSize)
        if isDark { waitForDarkScreen(in: app) }
        captureToday(in: app, style: style)
        captureSettings(in: app, style: style)
        captureArticles(in: app, style: style)
        captureTerms(in: app, style: style)

        app = XCUIApplication.launch(scene: "review", textSize: textSize)
        captureReview(in: app, style: style)
    }

    /// 切り替えが効かないと、ライトの画像のまま成功してしまうので、画面の色で確かめる。
    @MainActor
    private func waitForDarkScreen(in app: XCUIApplication) {
        XCTAssertTrue(app.buttons["覚える"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.waitUntil { app.isScreenDark }, "画面がダークにならない")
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
