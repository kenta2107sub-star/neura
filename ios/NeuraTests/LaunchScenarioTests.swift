import NeuraCore
import XCTest
@testable import Neura

@MainActor
final class LaunchScenarioTests: XCTestCase {
    func testScenarioComesOnlyFromTheLaunchArgument() {
        XCTAssertNil(LaunchScenario.requested(in: ["Neura"]))
        XCTAssertEqual(LaunchScenario.requested(in: ["Neura", "-uiTesting", "standard"]), .standard)
    }

    /// 固定のデータがアプリに入っていて、すべて読める。
    func testStandardSceneLoadsBundledContent() async {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        XCTAssertFalse(model.lastUpdateFailed)
        XCTAssertEqual(model.todaysArticles?.isToday, true)
        XCTAssertEqual(model.todayPick?.term.id, "rag")
    }

    func testLongArticleSceneHasABodyOf210000Characters() async throws {
        let model = LaunchScenario.longArticle.makeModel()
        await model.refresh(force: false)
        XCTAssertFalse(model.lastUpdateFailed)
        let article = try XCTUnwrap(model.library.article(id: "https://example.com/articles/very-long"))
        let body = try XCTUnwrap(article.article.body)
        XCTAssertGreaterThanOrEqual(body.count, 210_000)
        XCTAssertEqual(MarkdownRow.rows(of: body).first?.block, .paragraph("長い本文の先頭です。"))
    }

    func testOfflineSceneHasNoContent() async {
        let model = LaunchScenario.offline.makeModel()
        await model.refresh(force: false)
        XCTAssertTrue(model.lastUpdateFailed)
        XCTAssertFalse(model.hasContent)
    }

    func testEmptyGlossarySceneHasOnlyArticles() async {
        let model = LaunchScenario.emptyGlossary.makeModel()
        await model.refresh(force: false)
        XCTAssertFalse(model.lastUpdateFailed)
        XCTAssertTrue(model.hasContent)
        XCTAssertTrue(model.terms.isEmpty)
        XCTAssertNil(model.todayPick)
    }

    func testFailedTermsSceneTellsTheFailure() async {
        let model = LaunchScenario.failedTerms.makeModel()
        await model.refresh(force: false)
        XCTAssertTrue(model.termsFailed)
        XCTAssertTrue(model.hasContent)
        XCTAssertTrue(model.terms.isEmpty)
    }

    /// UI テストが使う、表のある用語と、記事から加えた用語。
    func testStandardSceneHasATableAndAnArticleTerm() async throws {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        XCTAssertEqual(model.term(id: "llm-slm")?.table?.columns.count, 4)
        let url = try XCTUnwrap(model.term(id: "moe")?.sourceArticleURL)
        XCTAssertNotNil(model.library.article(url: url))
    }

    /// 長い名前の用語が今日の用語になり、覚えると翌日の復習に出る。
    func testLongNameSceneShowsItTodayAndInReview() async throws {
        let name = "グラフDB・ベクトルDB・RDB・NoSQL"
        let directory = newDirectory()
        let model = try UITestLaunch(scenario: .longName, daysLater: 0, keepsData: false).makeModel(in: directory)
        await model.refresh(force: false)
        XCTAssertFalse(model.lastUpdateFailed)
        XCTAssertEqual(model.terms.count, 3)
        XCTAssertEqual(model.todayPick?.term.name, name)
        XCTAssertEqual(model.todayPick?.term.table?.columns.count, 3)
        model.learnToday()

        let next = try UITestLaunch(scenario: .longName, daysLater: 1, keepsData: true).makeModel(in: directory)
        await next.load()
        XCTAssertEqual(next.reviewQueue.map(\.name), [name])
    }

    // MARK: - UI テストの起動

    /// UI テスト用の、まだない保存先。記録のファイルを開いたまま消さないように、使い終わっても消さない。
    private func newDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("launch-\(UUID().uuidString)", isDirectory: true)
    }

    func testLaunchOptionsComeFromTheArguments() {
        XCTAssertNil(UITestLaunch.requested(in: ["Neura"]))
        XCTAssertEqual(
            UITestLaunch.requested(in: ["Neura", "-uiTesting", "standard"]),
            UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false))
        let arguments = ["Neura", "-uiTesting", "review", "-uiTestingDay", "2", "-uiTestingKeepsData"]
        XCTAssertEqual(
            UITestLaunch.requested(in: arguments), UITestLaunch(scenario: .review, daysLater: 2, keepsData: true))
    }

    func testRecordsAndContentAreKeptWhenAsked() async throws {
        let directory = newDirectory()
        let first = try UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false).makeModel(in: directory)
        await first.refresh(force: false)
        first.learnToday()
        XCTAssertNil(first.errorMessage)

        // 翌日。通信できなくても、保存した内容が出る
        let next = try UITestLaunch(scenario: .offline, daysLater: 1, keepsData: true).makeModel(in: directory)
        await next.load()
        XCTAssertEqual(next.reviewQueue.map(\.id), ["rag"])
        XCTAssertEqual(next.todaysArticles?.isToday, false)
        XCTAssertEqual(next.lastUpdatedText, "12月23日(水) 12:00")
    }

    func testEarlierRecordsAndContentAreRemovedByDefault() async throws {
        let directory = newDirectory()
        // 記録のファイルを開かずに、前の起動で残ったものを置く
        let content = directory.appendingPathComponent("Content", isDirectory: true)
        let earlier = LaunchScenario.standard.makeModel(directory: content)
        await earlier.refresh(force: false)
        XCTAssertTrue(earlier.hasContent)
        let marker = directory.appendingPathComponent("earlier")
        try Data().write(to: marker)

        let fresh = try UITestLaunch(scenario: .offline, daysLater: 1, keepsData: false).makeModel(in: directory)
        await fresh.load()
        XCTAssertFalse(fresh.hasContent)
        XCTAssertTrue(fresh.reviewStates.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }

    /// 実際に公開している59語のすべてに、絵がある。
    func testCollectionSceneHasEveryTermWithItsPicture() async throws {
        let model = try UITestLaunch(scenario: .collection, daysLater: 0, keepsData: false)
            .makeModel(in: newDirectory())
        await model.refresh(force: false)
        XCTAssertEqual(model.terms.count, 59)
        XCTAssertEqual(model.terms.filter { TermPicture.of($0.id) == nil }.map(\.id), [])
        XCTAssertEqual(model.collectedCount, 14)
        XCTAssertEqual(model.reviewQueue.map(\.id), ["embedding", "etl-vs-elt", "llm", "mcp", "rag"])
        XCTAssertNotNil(model.todayPick)
    }

    func testReviewSceneStartsWithThreeDueTerms() async throws {
        let directory = newDirectory()
        let model = try UITestLaunch(scenario: .review, daysLater: 0, keepsData: false).makeModel(in: directory)
        await model.refresh(force: false)
        XCTAssertEqual(model.reviewQueue.map(\.id), ["llm-slm", "moe", "rag"])
        XCTAssertNil(model.todayPick)
        model.answer(.remembered, for: "llm-slm")
        let again = try UITestLaunch(scenario: .review, daysLater: 0, keepsData: true).makeModel(in: directory)
        await again.load()
        XCTAssertEqual(again.reviewQueue.map(\.id), ["moe", "rag"])
    }
}
