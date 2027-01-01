import NeuraCore
import Testing

/// 古い内容の結果や、まだ探していないことを、「見つかりませんでした」と表示しないための判断。
@MainActor @Test func nothingFoundIsShownOnlyForTheCurrentContent() async throws {
    let search = ArticleSearch(debounce: .zero)
    let library = try ArticleLibrary(digests: [makeDigest("2026-12-23", [makeArticle(title: "RAG")])])
    #expect(!search.foundNothing(contentVersion: 1))
    let missing = ArticleQuery(text: "見つからない語", filter: .all, favorites: [], contentVersion: 1)
    await search.run(missing, in: library)
    #expect(search.foundNothing(contentVersion: 1))
    // 新しい内容を、まだ探していない
    #expect(!search.foundNothing(contentVersion: 2))
    await search.run(ArticleQuery(text: "rag", filter: .all, favorites: [], contentVersion: 2), in: library)
    #expect(!search.foundNothing(contentVersion: 2))
}
