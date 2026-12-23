import Foundation
import NeuraCore
import Testing
@testable import Neura

@MainActor
@Suite struct LaunchScenarioTests {
    @Test func scenarioComesOnlyFromTheLaunchArgument() {
        #expect(LaunchScenario.requested(in: ["Neura"]) == nil)
        #expect(LaunchScenario.requested(in: ["Neura", "-uiTesting", "standard"]) == .standard)
    }

    /// 固定のデータがアプリに入っていて、すべて読める。
    @Test func standardSceneLoadsBundledContent() async {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        #expect(!model.lastUpdateFailed)
        #expect(model.todaysArticles?.isToday == true)
        #expect(model.todayPick?.term.id == "rag")
    }

    @Test func longArticleSceneHasABodyOf210000Characters() async throws {
        let model = LaunchScenario.longArticle.makeModel()
        await model.refresh(force: false)
        #expect(!model.lastUpdateFailed)
        let article = try #require(model.library.article(id: "https://example.com/articles/very-long"))
        let body = try #require(article.article.body)
        #expect(body.count >= 210_000)
        #expect(MarkdownRow.rows(of: body).first?.block == .paragraph("長い本文の先頭です。"))
    }

    @Test func offlineSceneHasNoContent() async {
        let model = LaunchScenario.offline.makeModel()
        await model.refresh(force: false)
        #expect(model.lastUpdateFailed && !model.hasContent)
    }

    @Test func emptyGlossarySceneHasOnlyArticles() async {
        let model = LaunchScenario.emptyGlossary.makeModel()
        await model.refresh(force: false)
        #expect(!model.lastUpdateFailed && model.hasContent)
        #expect(model.terms.isEmpty && model.todayPick == nil)
    }

    /// UI テストが使う、表のある用語と、記事から加えた用語。
    @Test func standardSceneHasATableAndAnArticleTerm() async throws {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        #expect(model.term(id: "llm-slm")?.table?.columns.count == 4)
        let url = try #require(model.term(id: "moe")?.sourceArticleURL)
        #expect(model.library.article(url: url) != nil)
    }

    // MARK: - UI テストの起動

    /// 使い終わったら消す、UI テスト用の保存先。
    private func withDirectory(_ body: (URL) async throws -> Void) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("launch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try await body(directory)
    }

    @Test func launchOptionsComeFromTheArguments() {
        #expect(UITestLaunch.requested(in: ["Neura"]) == nil)
        #expect(UITestLaunch.requested(in: ["Neura", "-uiTesting", "standard"])
            == UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false))
        let arguments = ["Neura", "-uiTesting", "review", "-uiTestingDay", "2", "-uiTestingKeepsData"]
        #expect(UITestLaunch.requested(in: arguments)
            == UITestLaunch(scenario: .review, daysLater: 2, keepsData: true))
    }

    @Test func recordsAndContentAreKeptOnlyWhenAsked() async throws {
        try await withDirectory { directory in
            let first = try UITestLaunch(scenario: .standard, daysLater: 0, keepsData: false).makeModel(in: directory)
            await first.refresh(force: false)
            first.learnToday()
            #expect(first.errorMessage == nil)

            // 翌日。通信できなくても、保存した内容が出る
            let next = try UITestLaunch(scenario: .offline, daysLater: 1, keepsData: true).makeModel(in: directory)
            await next.load()
            #expect(next.reviewQueue.map(\.id) == ["rag"])
            #expect(next.todaysArticles?.isToday == false)
            #expect(next.lastUpdatedText == "12月23日(水) 12:00")

            let fresh = try UITestLaunch(scenario: .offline, daysLater: 1, keepsData: false).makeModel(in: directory)
            await fresh.load()
            #expect(!fresh.hasContent && fresh.reviewStates.isEmpty)
        }
    }

    @Test func reviewSceneStartsWithThreeDueTerms() async throws {
        try await withDirectory { directory in
            let model = try UITestLaunch(scenario: .review, daysLater: 0, keepsData: false).makeModel(in: directory)
            await model.refresh(force: false)
            #expect(model.reviewQueue.map(\.id) == ["llm-slm", "moe", "rag"])
            #expect(model.todayPick == nil)
            model.answer(.remembered, for: "llm-slm")
            let again = try UITestLaunch(scenario: .review, daysLater: 0, keepsData: true).makeModel(in: directory)
            await again.load()
            #expect(again.reviewQueue.map(\.id) == ["moe", "rag"])
        }
    }
}
