import Foundation
import Testing
import NeuraCore

private func day(_ text: String) -> DayKey { DayKey(text)! }

private func titles(_ articles: [LibraryArticle]) -> [String] { articles.map(\.article.title) }

// MARK: - 一覧

@Test func listsNewestDeliveryFirstAndKeepsFileOrder() throws {
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-22", "19:00", [makeArticle("https://example.com/1", title: "前日")]),
        makeDigest("2026-12-23", "13:00", [makeArticle("https://example.com/2", title: "昼")]),
        makeDigest("2026-12-23", "19:00", [
            makeArticle("https://example.com/3", title: "夜1"), makeArticle("https://example.com/4", title: "夜2"),
        ]),
    ])
    #expect(titles(library.articles) == ["夜1", "夜2", "昼", "前日"])
    let first = try #require(library.articles.first)
    #expect(first.deliveredOn == day("2026-12-23") && first.time == "19:00")
    #expect(first.id == "https://example.com/3")
}

@Test func emptyDigestIsIgnored() throws {
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-22", [makeArticle()]),
        makeDigest("2026-12-23", []),
    ])
    #expect(library.articles.count == 1)
    let today = try #require(library.today(jst: day("2026-12-23")))
    #expect(today.day == day("2026-12-22") && !today.isToday)
}

@Test func duplicateURLKeepsNewestDelivery() throws {
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-22", [makeArticle("https://example.com/a/", title: "古い")]),
        makeDigest("2026-12-23", [
            makeArticle("https://example.com/a", title: "新しい"),
            makeArticle("https://example.com/item?id=1", title: "1"),
            makeArticle("https://example.com/item?id=2", title: "2"),
        ]),
    ])
    #expect(titles(library.articles) == ["新しい", "1", "2"])
}

@Test(arguments: [
    ("https://example.com/a/", "https://example.com/a"),
    ("https://example.com/", "https://example.com"),
    ("https://example.com/a///", "https://example.com/a"),
    ("https://example.com//", "https://example.com"),
    ("https://example.com/a//b%2F/", "https://example.com/a//b%2F"),
    ("https://example.com/a/?q=1", "https://example.com/a?q=1"),
    ("https://example.com/item?id=1", "https://example.com/item?id=1"),
    ("https://example.com/a?next=/b/", "https://example.com/a?next=/b/"),
])
func keyDropsOnlyTheTrailingSlashOfThePath(url: String, key: String) {
    #expect(ArticleLibrary.key(for: URL(string: url)!) == key)
}

/// 1文字ずつ書き戻すと、長さの2乗の時間がかかる。
@Test(.timeLimit(.minutes(1))) func keyOfManyTrailingSlashesIsFast() throws {
    let url = try #require(URL(string: "https://example.com/a" + String(repeating: "/", count: 300_000)))
    let clock = ContinuousClock()
    var key = ""
    let time = clock.measure { key = ArticleLibrary.key(for: url) }
    #expect(key == "https://example.com/a")
    #expect(time < .seconds(2))
}

// MARK: - 今日の記事

@Test func todayMergesTwoDeliveries() throws {
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-23", "13:00", [
            makeArticle("https://example.com/1", title: "昼"), makeArticle("https://example.com/2", title: "昼の再掲"),
        ]),
        makeDigest("2026-12-23", "19:00", [makeArticle("https://example.com/2/", title: "夜")]),
    ])
    let today = try #require(library.today(jst: day("2026-12-23")))
    #expect(today.isToday && today.day == day("2026-12-23"))
    #expect(titles(today.articles) == ["夜", "昼"])
}

@Test(arguments: ["2026-12-24", "2026-12-21", "2026-12-01"])
func todayFallsBackToLatest(jst: String) throws {
    // 要求した日に記事がなければ、その日より後の配信も含めて最新の日を返す
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-20", [makeArticle("https://example.com/1", title: "古い")]),
        makeDigest("2026-12-23", [makeArticle("https://example.com/2", title: "最新")]),
    ])
    let today = try #require(library.today(jst: day(jst)))
    #expect(!today.isToday && today.day == day("2026-12-23"))
    #expect(titles(today.articles) == ["最新"])
}

@Test func redeliveredArticleAppearsOnlyOnTheLaterDay() throws {
    let library = try ArticleLibrary(digests: [
        makeDigest("2026-12-22", [
            makeArticle("https://example.com/1", title: "再掲"), makeArticle("https://example.com/2", title: "前日"),
        ]),
        makeDigest("2026-12-23", [makeArticle("https://example.com/1", title: "再掲")]),
    ])
    #expect(try titles(#require(library.today(jst: day("2026-12-22"))).articles) == ["前日"])
    #expect(try titles(#require(library.today(jst: day("2026-12-23"))).articles) == ["再掲"])
}

@Test func todayIsNilWithoutArticles() throws {
    #expect(ArticleLibrary(digests: []).today(jst: day("2026-12-23")) == nil)
    #expect(try ArticleLibrary(digests: [makeDigest("2026-12-23", [])]).today(jst: day("2026-12-23")) == nil)
}

// MARK: - 絞り込みと検索

private func searchLibrary() throws -> ArticleLibrary {
    try ArticleLibrary(digests: [makeDigest("2026-12-23", [
        makeArticle("https://example.com/1", title: "Claude の新機能", body: "動画を扱える", category: .news),
        makeArticle("https://example.com/2", title: "研究の話", summary: "ﾁｬﾝｸ分割", category: .research, oss: true),
        makeArticle("https://example.com/3/", title: "事例", keyPoints: ["Claude を導入"], category: .useCase),
    ])])
}

@Test func searchRequiresAllWordsAndIgnoresWidthAndCase() throws {
    let library = try searchLibrary()
    #expect(titles(library.search("ｃｌａｕｄｅ 動画", filter: .all, favorites: [])) == ["Claude の新機能"])
    #expect(titles(library.search("ｃｌａｕｄｅ　動画", filter: .all, favorites: [])) == ["Claude の新機能"])
    #expect(titles(library.search("CLAUDE", filter: .all, favorites: [])) == ["Claude の新機能", "事例"])
    #expect(titles(library.search("チャンク", filter: .all, favorites: [])) == ["研究の話"])
    #expect(library.search("claude 分割", filter: .all, favorites: []).isEmpty)
}

@Test func searchDoesNotJoinTwoFields() throws {
    // タイトルの末尾と要約の先頭をつないだ語には一致しない
    #expect(try searchLibrary().search("話ﾁｬﾝｸ", filter: .all, favorites: []).isEmpty)
}

@Test(arguments: ["", "  　\n"])
func blankQueryReturnsEverything(query: String) throws {
    #expect(try searchLibrary().search(query, filter: .all, favorites: []).count == 3)
}

@Test func filtersByCategoryOSSAndFavorites() throws {
    let library = try searchLibrary()
    #expect(titles(library.search("", filter: .category(.research), favorites: [])) == ["研究の話"])
    #expect(library.search("", filter: .category(.tool), favorites: []).isEmpty)
    #expect(titles(library.search("", filter: .oss, favorites: [])) == ["研究の話"])
    let favorites: Set = ["https://example.com/1", "https://example.com/3"]
    #expect(titles(library.search("", filter: .favorites, favorites: favorites)) == ["Claude の新機能", "事例"])
    #expect(titles(library.search("導入", filter: .favorites, favorites: favorites)) == ["事例"])
}
