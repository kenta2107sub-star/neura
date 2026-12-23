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
}
