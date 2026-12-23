import Foundation
import Testing
import NeuraCore

private func matches(_ name: String, in text: String) throws -> Bool {
    let matcher = try TermMatcher(terms: [makeTerm(name)])
    return try !matcher.terms(in: makeArticle(body: text)).isEmpty
}

@Test(arguments: [
    ("RAGを使う", true), ("storageの話", false), ("GraphRAG", false), ("(RAG)", true), ("rag doll", false),
    ("ＲＡＧとは", true), ("RAG2", false), ("2RAG", false), ("RAGs", false), ("storage と RAG", true),
    ("GraphRAG、RAG", true), ("RAG", true),
])
func acronymNeedsWordBoundaryAndCase(text: String, expected: Bool) throws {
    #expect(try matches("RAG", in: text) == expected)
}

@Test(arguments: [("GPT-4を使う", true), ("gpt-4", false)])
func upperCaseNamesWithDigitsAreCaseSensitive(text: String, expected: Bool) throws {
    #expect(try matches("GPT-4", in: text) == expected)
}

@Test func mixedCaseNamesIgnoreCase() throws { #expect(try matches("LangChain", in: "langchain入門")) }

@Test func singleLetterNamesIgnoreCase() throws { #expect(try matches("R", in: "r 言語")) }

@Test func asciiNamesNeedBoundaryInAnyCase() throws { #expect(try !matches("LangChain", in: "LangChains")) }

@Test func japaneseNamesMatchInsideText() throws { #expect(try matches("チャンク", in: "文書をチャンクに分ける")) }

@Test(arguments: [("チャンク", "ﾁｬﾝｸに分ける"), ("Ｇraph理論", "graph理論の本"), ("ＲＡＧ", "RAGを使う")])
func namesAndTextIgnoreWidth(name: String, text: String) throws {
    #expect(try matches(name, in: text))
}

@Test func matchesEveryNameInEveryField() throws {
    let term = try makeTerm("RAG", fullName: "Retrieval-Augmented Generation", aliases: ["検索拡張生成"])
    let matcher = TermMatcher(terms: [term])
    let articles = try [
        makeArticle(title: "RAG入門"),
        makeArticle(summary: "retrieval-augmented generation の話"),
        makeArticle(keyPoints: ["検索拡張生成を使う"]),
        makeArticle(body: "本文の RAG"),
    ]
    for article in articles {
        #expect(matcher.terms(in: article) == [term])
    }
    #expect(try matcher.terms(in: makeArticle()).isEmpty)
}

@Test func emptyNamesMatchNothing() throws {
    let matcher = try TermMatcher(terms: [makeTerm("RAG", fullName: "", aliases: [" ", "　"])])
    #expect(try matcher.terms(in: makeArticle(body: "何かの 本文")).isEmpty)
}

@Test func returnsMatchedTermsInTheGivenOrder() throws {
    let terms = try [makeTerm("LLM"), makeTerm("RAG"), makeTerm("MCP")]
    let found = try TermMatcher(terms: terms).terms(in: makeArticle(body: "MCP と LLM"))
    #expect(found.map(\.name) == ["LLM", "MCP"])
}

@Test func listsTheNewestArticlesForATerm() throws {
    let digests = try (1...12).map { number in
        try makeDigest(String(format: "2026-12-%02d", number), [
            makeArticle("https://example.com/\(number)", title: "RAG \(number)"),
            makeArticle("https://example.com/x\(number)", title: "別の話"),
        ])
    }
    let library = ArticleLibrary(digests: digests)
    let term = try makeTerm("RAG")
    let matcher = TermMatcher(terms: [term])
    #expect(matcher.articles(for: term, in: library).map(\.article.title) == (3...12).reversed().map { "RAG \($0)" })
    #expect(matcher.articles(for: term, in: library, limit: 2).map(\.article.title) == ["RAG 12", "RAG 11"])
}

@Test func matchingRealArticlesTakesUnderOneSecond() throws {
    let library = ArticleLibrary(digests: try realDigests())
    let longest = try #require(library.articles.max { ($0.article.body?.count ?? 0) < ($1.article.body?.count ?? 0) })
    let terms = try (0..<60).map { try makeTerm("存在しない用語\($0)", aliases: ["Nothing\($0)", "NONE\($0)"]) }
    let matcher = TermMatcher(terms: terms)
    let perArticle = ContinuousClock().measure { _ = matcher.terms(in: longest.article) }
    #expect(perArticle < .seconds(1), "\(perArticle)")
    // 一致しない用語は、全記事の全文を最後まで調べる
    let perTerm = ContinuousClock().measure { _ = matcher.articles(for: terms[0], in: library) }
    #expect(perTerm < .seconds(1), "\(perTerm)")
}

@Test func listsArticlesByTheNamesOfThePassedTerm() throws {
    let library = try ArticleLibrary(digests: [makeDigest("2026-12-23", [makeArticle(title: "検索拡張生成の話")])])
    let matcher = try TermMatcher(terms: [makeTerm("RAG")])
    // matcher が知らない用語でも、別名が増えた用語でも、渡した用語の名前で探す
    #expect(try matcher.articles(for: makeTerm("検索拡張生成"), in: library).count == 1)
    #expect(try matcher.articles(for: makeTerm("RAG", aliases: ["検索拡張生成"]), in: library).count == 1)
}

@Test(arguments: [0, -1])
func nonPositiveLimitReturnsNoArticles(limit: Int) throws {
    let library = try ArticleLibrary(digests: [makeDigest("2026-12-23", [makeArticle(title: "RAG")])])
    let term = try makeTerm("RAG")
    #expect(TermMatcher(terms: [term]).articles(for: term, in: library, limit: limit).isEmpty)
}
