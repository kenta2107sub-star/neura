import Foundation
import NeuraCore
import Testing

private func library() throws -> ArticleLibrary {
    try ArticleLibrary(digests: [
        makeDigest("2026-12-22", [makeArticle("https://example.com/1", title: "RAG の研究", category: .research)]),
        makeDigest("2026-12-23", "13:00", [makeArticle("https://example.com/2", title: "昼", category: .news)]),
        makeDigest("2026-12-23", "19:00", [
            makeArticle("https://example.com/3", title: "RAG の事例", category: .useCase),
            makeArticle("https://example.com/4", title: "道具", category: .tool, oss: true),
        ]),
    ])
}

private func query(
    _ text: String = "", _ filter: ArticleFilter = .all, favorites: Set<String> = [], version: Int = 1
) -> ArticleQuery {
    ArticleQuery(text: text, filter: filter, favorites: favorites, contentVersion: version)
}

@MainActor private func titles(_ search: ArticleSearch) -> [[String]]? {
    search.sections?.map { $0.articles.map(\.article.title) }
}

@Test func filterChoicesAreInTheOrderOfTheScreen() {
    #expect(ArticleFilter.choices.map(\.title) == ["すべて", "ニュース", "研究", "活用事例", "ツール", "OSS", "お気に入り"])
    #expect(ArticleFilter.choices.first == .all && ArticleFilter.choices.last == .favorites)
}

@Test func favoritesMatterOnlyForTheFavoritesFilter() {
    // お気に入りを変えただけで、検索をやり直さない
    #expect(query(favorites: ["a"]) == query(favorites: ["b"]))
    #expect(query("", .favorites, favorites: ["a"]) != query("", .favorites, favorites: ["b"]))
}

@Test func articleIsFoundByID() throws {
    let library = try library()
    #expect(library.article(id: "https://example.com/3")?.article.title == "RAG の事例")
    #expect(library.article(id: "https://example.com/none") == nil)
}

@Test func articleIsFoundByURL() throws {
    let library = try library()
    // 末尾の `/` だけが違っても、同じ記事
    #expect(library.article(url: URL(string: "https://example.com/3/")!)?.article.title == "RAG の事例")
    #expect(library.article(url: URL(string: "https://example.com/none")!) == nil)
}

@MainActor
@Suite struct ArticleSearchTests {
    @Test func sectionsAreGroupedByDeliveryDay() async throws {
        let search = ArticleSearch()
        #expect(search.sections == nil)
        await search.run(query(), in: try library())
        #expect(search.sections?.map(\.day.description) == ["2026-12-23", "2026-12-22"])
        #expect(titles(search) == [["RAG の事例", "道具", "昼"], ["RAG の研究"]])
    }

    @Test func filterAndTextAreCombined() async throws {
        let search = ArticleSearch(debounce: .zero)
        let library = try library()
        await search.run(query("rag", .category(.useCase)), in: library)
        #expect(titles(search) == [["RAG の事例"]])
        await search.run(query("", .oss), in: library)
        #expect(titles(search) == [["道具"]])
        await search.run(query("", .favorites, favorites: ["https://example.com/1"]), in: library)
        #expect(titles(search) == [["RAG の研究"]])
        await search.run(query("見つからない語"), in: library)
        #expect(titles(search) == [])
    }

    /// 文字の入力だけを待つ。最初の表示、絞り込み、消去は待たない。
    @Test func onlyTypingWaits() async throws {
        let search = ArticleSearch(debounce: .seconds(600))
        let library = try library()
        await search.run(query(), in: library)
        await search.run(query("", .oss), in: library)
        #expect(titles(search) == [["道具"]])

        let typing = Task { await search.run(query("rag", .oss), in: library) }
        try await Task.sleep(for: .milliseconds(50))
        #expect(titles(search) == [["道具"]], "結果が出るまで、前の結果を残す")
        typing.cancel()
        await typing.value
        #expect(titles(search) == [["道具"]], "取り消した検索の結果は使わない")

        await search.run(query("", .all), in: library)
        #expect(titles(search)?.count == 2)
    }

    /// 取り消されなくても、後から始めた検索の結果を残す。
    @Test func olderSearchDoesNotReplaceANewerResult() async throws {
        let search = ArticleSearch(debounce: .milliseconds(200))
        let library = try library()
        await search.run(query(), in: library)
        async let older: Void = search.run(query("rag"), in: library)
        try await Task.sleep(for: .milliseconds(20))
        await search.run(query("", .oss), in: library)
        await older
        #expect(titles(search) == [["道具"]])
    }

    /// 入力を元に戻したときは、待っている途中の検索をやめて、出ている結果を使う。
    @Test func returningToTheShownQueryDropsThePendingOne() async throws {
        let search = ArticleSearch(debounce: .milliseconds(200))
        let library = try library()
        await search.run(query(), in: library)
        async let pending: Void = search.run(query("rag"), in: library)
        try await Task.sleep(for: .milliseconds(20))
        await search.run(query(), in: library)
        await pending
        #expect(titles(search)?.count == 2)
    }

    @Test func newContentIsSearchedAgain() async throws {
        let search = ArticleSearch()
        await search.run(query(), in: ArticleLibrary(digests: []))
        #expect(titles(search) == [])
        await search.run(query(version: 2), in: try library())
        #expect(titles(search)?.count == 2)
    }
}
