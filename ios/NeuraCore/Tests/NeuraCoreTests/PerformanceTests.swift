import Foundation
import NeuraCore
import Testing

/// テストの引数にする長い文字列。そのまま渡すと全文が1行で書き出され、
/// GitHub Actions のログに、その後の結果が残らなかった。始まりと長さだけを書き出す。
struct LongText: CustomTestStringConvertible, Sendable {
    let text: String

    var testDescription: String { "\(String(text.prefix(12)).debugDescription)… \(text.utf8.count)B" }

    static func all(_ texts: [String]) -> [LongText] {
        texts.map { LongText(text: $0) }
    }
}

/// 処理時間が入力の大きさに比例することの確認。速さの目標ではないので、上限は余裕を持たせる。
/// CPU を取り合わないように、1件ずつ実行する。
@Suite(.serialized) struct PerformanceTests {
    private let limit = Duration.seconds(5)

    private func expectWithinLimit(_ work: () -> Void) {
        let elapsed = ContinuousClock().measure(work)
        #expect(elapsed < limit, "\(elapsed)")
    }

    // MARK: - 本文の解析

    @Test func longestRealBodyParses() throws {
        let bodies = try realDigests().flatMap(\.articles).compactMap(\.body)
        let longest = try #require(bodies.max { $0.utf8.count < $1.utf8.count })
        var blocks: [MarkdownBlock] = []
        expectWithinLimit { blocks = MarkdownParser.parse(longest) }
        #expect(!blocks.isEmpty)
    }

    @Test(arguments: LongText.all([
        String(repeating: "![", count: 100_000), String(repeating: "`a``", count: 50_000),
        String(repeating: "- a\n", count: 50_000), "a\n" + String(repeating: "  b\n", count: 50_000),
        "- a\n" + String(repeating: "  b\n", count: 50_000), String(repeating: "> ![](u)\n", count: 20_000),
        "## " + String(repeating: "a。## b ", count: 30_000),
        String(repeating: "a|", count: 50_000) + "\n-|-\n" + String(repeating: "|\n", count: 50_000),
        String(repeating: "a|", count: 30) + "\n" + String(repeating: "-|", count: 30) + "\n"
            + String(repeating: "|\n", count: 104_000),
        String(repeating: "![](", count: 30_000) + "\n" + String(repeating: ")", count: 30_000),
    ]))
    func repetitiveInputParses(source: LongText) {
        expectWithinLimit { _ = MarkdownParser.parse(source.text) }
    }

    // MARK: - 章と段落

    @Test func longestRealBodyIsDividedIntoRows() throws {
        let bodies = try realDigests().flatMap(\.articles).compactMap(\.body)
        let longest = try #require(bodies.max { $0.utf8.count < $1.utf8.count })
        var reading = Reading(body: "")
        expectWithinLimit { reading = Reading(body: longest) }
        #expect(!reading.rows.isEmpty)
    }

    @Test(arguments: LongText.all([
        String(repeating: "1. a\n\n", count: 50_000), String(repeating: "（", count: 100_000),
        String(repeating: "見出し\n\n", count: 50_000), String(repeating: "**a。`", count: 50_000),
    ]))
    func repetitiveInputIsDividedIntoRows(source: LongText) {
        expectWithinLimit { _ = Reading(body: source.text) }
        expectWithinLimit { _ = SentenceSplitter.paragraphs(source.text) }
    }

    // MARK: - 検索と照合

    @Test func searchingRealArticles() throws {
        let library = ArticleLibrary(digests: try realDigests())
        #expect(library.articles.count >= 745)
        var found: [LibraryArticle] = []
        // 一致しない語は、全記事の全文を最後まで調べる
        for query in ["存在しない語句", "ｃｌａｕｄｅ 動画"] {
            expectWithinLimit { found = library.search(query, filter: .all, favorites: []) }
        }
        #expect(!found.isEmpty)
    }

    @Test func matchingRealArticles() throws {
        let library = ArticleLibrary(digests: try realDigests())
        let longest = try #require(
            library.articles.max { ($0.article.body?.count ?? 0) < ($1.article.body?.count ?? 0) })
        let terms = try (0..<60).map { try makeTerm("存在しない用語\($0)", aliases: ["Nothing\($0)", "NONE\($0)"]) }
        let matcher = TermMatcher(terms: terms)
        expectWithinLimit { _ = matcher.terms(in: longest.article) }
        // 一致しない用語は、全記事の全文を最後まで調べる
        expectWithinLimit { _ = matcher.articles(for: terms[0], in: library) }
    }

    /// 記事を開くたびに調べるので、一番長い本文と用語の数で確かめる。
    @Test(arguments: [60, 300])
    func firstMentionsInTheLongestRealBody(count: Int) throws {
        let bodies = try realDigests().flatMap(\.articles).compactMap(\.body)
        let longest = try #require(bodies.max { $0.count < $1.count })
        // 画面の行は多いと約2,500なので、短く区切る
        let characters = Array(longest)
        let rows = stride(from: 0, to: characters.count, by: 84)
            .map { String(characters[$0..<min($0 + 84, characters.count)]) }
        // 本文にある語と、ない語の両方を調べる
        let words = ["AI", "モデル", "データ", "エージェント", "学習", "RAG", "LLM", "の"]
        let terms = try (0..<count).map { number in
            try makeTerm(number < words.count ? words[number] : "存在しない用語\(number)", aliases: ["Nothing\(number)"])
        }
        let matcher = TermMatcher(terms: terms)
        var found: [[TermMention]] = []
        let elapsed = ContinuousClock().measure { found = matcher.firstMentions(in: rows) }
        print("firstMentions: \(count) terms, \(rows.count) rows, \(longest.count) characters: \(elapsed)")
        #expect(elapsed < limit, "\(elapsed)")
        #expect(found.count == rows.count)
        #expect(!found.joined().isEmpty)
    }

    /// 長い名前に隠れる一致が、何万か所もある行。
    @Test func firstMentionsInRepetitiveText() throws {
        let matcher = try TermMatcher(terms: [makeTerm("AI"), makeTerm("生成AI")])
        let text = String(repeating: "生成AI", count: 50_000)
        expectWithinLimit { _ = matcher.firstMentions(in: [text]) }
    }

    /// 1文字ずつ比べ直す方法では終わらない長さの、部分的な一致が続く本文。
    @Test func searchingRepetitiveText() throws {
        let body = String(repeating: "a", count: 1_000_000)
        let library = try ArticleLibrary(digests: [makeDigest("2026-12-23", [makeArticle(body: body)])])
        var found: [LibraryArticle] = []
        let query = String(repeating: "a", count: 10_000) + "b"
        expectWithinLimit { found = library.search(query, filter: .all, favorites: []) }
        #expect(found.isEmpty)
    }

    /// 単語の区切りに合わない一致が、20万か所ある本文。
    @Test func matchingRepetitiveText() throws {
        let article = try makeArticle(body: String(repeating: "xRAG", count: 200_000))
        let matcher = try TermMatcher(terms: [makeTerm("RAG")])
        var found: [Term] = []
        expectWithinLimit { found = matcher.terms(in: article) }
        #expect(found.isEmpty)
    }
}
