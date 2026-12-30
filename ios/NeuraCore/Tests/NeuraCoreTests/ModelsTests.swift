import Foundation
import Testing
import NeuraCore

// MARK: - 実データ

private func rawArray(_ file: URL, _ key: String) throws -> [[String: Any]] {
    let object = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
    return try #require((object as? [String: Any])?[key] as? [[String: Any]])
}

@Test func decodesEveryRealDigest() throws {
    let files = try realDataFiles(prefix: "2")
    #expect(files.count >= 168)
    for file in files {
        let digest = try ContentDecoder.digest(Data(contentsOf: file))
        // 2026-06-29_23.json は記事が0件。元の件数と比べる
        #expect(try digest.articles.count == rawArray(file, "articles").count, "\(file.lastPathComponent)")
    }
}

@Test func decodesTheRealIndex() throws {
    let file = dataDirectory.appendingPathComponent("index.json")
    let entries = try ContentDecoder.index(Data(contentsOf: file))
    #expect(try entries.count == rawArray(file, "digests").count)
    #expect(!entries.isEmpty)
}

// MARK: - 記事

private let validArticle = """
{"url":"https://example.com/a","title_ja":"題","summary_ja":"要約","key_points":["点1","点2"],
 "translation_ja":"## 本文","category":"研究","importance":4,"source":"Zenn",
 "published_at":"2026-12-22T12:06:15Z"}
"""

private func articleJSON(_ overrides: [String: Any?]) throws -> Data {
    var object = try #require(
        JSONSerialization.jsonObject(with: Data(validArticle.utf8)) as? [String: Any])
    for (key, value) in overrides {
        if let value { object[key] = value } else { object.removeValue(forKey: key) }
    }
    return try JSONSerialization.data(withJSONObject: object)
}

private func digestJSON(_ articles: String) -> Data {
    Data(#"{"date":"2026-12-23","time":"19:00","generated_at":"x","articles":[\#(articles)]}"#.utf8)
}

private func decodeArticle(_ overrides: [String: Any?] = [:]) throws -> Article {
    let json = String(decoding: try articleJSON(overrides), as: UTF8.self)
    return try #require(ContentDecoder.digest(digestJSON(json)).articles.first)
}

@Test func decodesEveryArticleField() throws {
    let digest = try ContentDecoder.digest(digestJSON(validArticle))
    #expect(digest.date == DayKey("2026-12-23"))
    #expect(digest.time == "19:00")
    let article = try #require(digest.articles.first)
    #expect(article.url.absoluteString == "https://example.com/a")
    #expect(article.title == "題")
    #expect(article.summary == "要約")
    #expect(article.keyPoints == ["点1", "点2"])
    #expect(article.body == "## 本文")
    #expect(article.category == .research)
    #expect(article.importance == 4)
    #expect(article.source == "Zenn")
    #expect(article.publishedAt == Date(timeIntervalSince1970: 1_797_941_175))
    #expect(article.oss == nil)
}

@Test func skipsOnlyTheBrokenArticle() throws {
    let data = digestJSON(#"{"url":5},"text",null,\#(validArticle)"#)
    #expect(try ContentDecoder.digest(data).articles.count == 1)
}

@Test(arguments: ["ftp://example.com/a", "javascript:alert(1)", "file:///etc/passwd", "example.com/a", "",
                  "https://", "https:///a", "http:/a", "https:a", "https://?q=1"])
func skipsArticlesWithoutWebURL(url: String) throws {
    let json = String(decoding: try articleJSON(["url": url]), as: UTF8.self)
    #expect(try ContentDecoder.digest(digestJSON(json)).articles.isEmpty)
}

@Test(arguments: [(2048, 1), (2049, 0)])
func skipsArticlesWithTooLongURL(length: Int, count: Int) throws {
    let start = "https://example.com/"
    let url = start + String(repeating: "a", count: length - start.utf8.count)
    let json = String(decoding: try articleJSON(["url": url]), as: UTF8.self)
    #expect(try ContentDecoder.digest(digestJSON(json)).articles.count == count)
}

@Test(arguments: [("HTTPS://Example.com/A?q=B", "https://Example.com/A?q=B"), ("Http://example.com", "http://example.com")])
func schemeBecomesLowercase(url: String, expected: String) throws {
    #expect(try decodeArticle(["url": url]).url.absoluteString == expected)
}

@Test(arguments: [
    (String(repeating: "題", count: 200), String(repeating: "題", count: 200)),
    (String(repeating: "題", count: 201), String(repeating: "題", count: 199) + "…"),
    // 1文字に重ねた記号も数える
    ("e" + String(repeating: "\u{301}", count: 5000), "e" + String(repeating: "\u{301}", count: 198) + "…"),
])
func longTitlesAreShortened(title: String, expected: String) throws {
    #expect(try decodeArticle(["title_ja": title]).title == expected)
    let json = validTerm.replacingOccurrences(of: "出典名", with: title)
    #expect(try #require(ContentDecoder.terms(termsJSON(json)).first).sources.map(\.title) == [expected])
}

@Test func unknownCategoryAndMissingKeyPointsAreAccepted() throws {
    let article = try decodeArticle(["category": "その他", "key_points": nil])
    #expect(article.category == nil && article.keyPoints.isEmpty)
}

@Test func emptyOrNullBodyBecomesNil() throws {
    #expect(try decodeArticle(["translation_ja": ""]).body == nil)
    #expect(try decodeArticle(["translation_ja": NSNull()]).body == nil)
}

@Test func emptySourceAndPublishedAtAreAccepted() throws {
    let article = try decodeArticle(["source": "", "published_at": ""])
    #expect(article.source == "" && article.publishedAt == nil)
}

@Test(arguments: ["2026-12-22T21:06:15+09:00", "2026-12-22T12:06:15.000Z"])
func readsOtherISO8601Forms(text: String) throws {
    #expect(try decodeArticle(["published_at": text]).publishedAt == Date(timeIntervalSince1970: 1_797_941_175))
}

private var validOSS: [String: Any] {
    [
        "repo": "owner/name", "what": "できること", "install": ["pip install name"],
        "examples": [["description": "例", "code": "print(1)"]],
        "license": "MIT", "source_url": "https://github.com/owner/name",
    ]
}

@Test func decodesOSSGuide() throws {
    let oss = try #require(decodeArticle(["oss": validOSS]).oss)
    #expect(oss.repo == "owner/name")
    #expect(oss.what == "できること")
    #expect(oss.install == ["pip install name"])
    #expect(oss.examples == [OSSExample(description: "例", code: "print(1)")])
    #expect(oss.license == "MIT")
    #expect(oss.sourceURL.absoluteString == "https://github.com/owner/name")
}

@Test func brokenOSSGuideKeepsTheArticle() throws {
    #expect(try decodeArticle(["oss": ["repo": 1]]).oss == nil)
    var unsafe = validOSS
    unsafe["source_url"] = "javascript:alert(1)"
    #expect(try decodeArticle(["oss": unsafe]).oss == nil)
}

@Test func articleSurvivesEncodingRoundTrip() throws {
    let article = try decodeArticle(["oss": validOSS])
    let restored = try JSONDecoder().decode(Article.self, from: JSONEncoder().encode(article))
    #expect(restored == article)
}

// MARK: - 一覧

@Test func skipsOnlyTheBrokenIndexEntry() throws {
    let json = #"{"digests":[{"file":1},{"date":"2026-12-23","time":"19:00","file":"2026-12-23_19","count":4}]}"#
    let entries = try ContentDecoder.index(Data(json.utf8))
    #expect(entries == [DigestEntry(file: "2026-12-23_19", date: DayKey("2026-12-23")!, time: "19:00", count: 4)])
}

@Test func rejectsMalformedFiles() {
    for text in ["", "{", "[]", "{}"] {
        let data = Data(text.utf8)
        #expect(throws: (any Error).self) { try ContentDecoder.digest(data) }
        #expect(throws: (any Error).self) { try ContentDecoder.index(data) }
        #expect(throws: (any Error).self) { try ContentDecoder.terms(data) }
    }
}

// MARK: - 用語

private let validTerm = """
{"id":"rag","name":"RAG","full_name":"Retrieval-Augmented Generation","aliases":["検索拡張生成"],
 "field":"RAG・データ","kind":"comparison","origin":"base","order":7,"short":"一言","detail":"詳しい説明",
 "use_cases":["例1"],"table":{"columns":["名前","用途"],"rows":[["a","b"]]},"related_ids":["chunk"],
 "source_article_url":"https://example.com/a",
 "sources":[{"title":"出典名","url":"https://example.com/s","retrieved_at":"2026-12-23"}],
 "added_at":"2026-12-23"}
"""

private func termsJSON(_ terms: String) -> Data {
    Data(#"{"schema_version":1,"updated_at":"2026-12-23T10:00:00Z","terms":[\#(terms)]}"#.utf8)
}

@Test func decodesEveryTermField() throws {
    let term = try #require(ContentDecoder.terms(termsJSON(validTerm)).first)
    #expect(term.id == "rag")
    #expect(term.name == "RAG")
    #expect(term.fullName == "Retrieval-Augmented Generation")
    #expect(term.aliases == ["検索拡張生成"])
    #expect(term.field == "RAG・データ")
    #expect(term.kind == .comparison)
    #expect(term.origin == .base)
    #expect(term.order == 7)
    #expect(term.short == "一言")
    #expect(term.detail == "詳しい説明")
    #expect(term.useCases == ["例1"])
    #expect(term.table == TermTable(columns: ["名前", "用途"], rows: [["a", "b"]]))
    #expect(term.relatedIDs == ["chunk"])
    #expect(term.sourceArticleURL?.absoluteString == "https://example.com/a")
    #expect(term.sources == [TermSource(
        title: "出典名", url: URL(string: "https://example.com/s")!, retrievedAt: DayKey("2026-12-23")!)])
    #expect(term.addedAt == DayKey("2026-12-23"))
}

@Test func acceptsNullOptionalTermFields() throws {
    let json = validTerm
        .replacingOccurrences(of: #""full_name":"Retrieval-Augmented Generation""#, with: #""full_name":null"#)
        .replacingOccurrences(of: #""order":7"#, with: #""order":null"#)
        .replacingOccurrences(of: #"{"columns":["名前","用途"],"rows":[["a","b"]]}"#, with: "null")
        .replacingOccurrences(of: #""source_article_url":"https://example.com/a""#, with: #""source_article_url":null"#)
    let term = try #require(ContentDecoder.terms(termsJSON(json)).first)
    #expect(term.fullName == nil && term.order == nil && term.table == nil && term.sourceArticleURL == nil)
}

@Test func skipsOnlyTheBrokenTerm() throws {
    let unknownKind = validTerm.replacingOccurrences(of: #""comparison""#, with: #""quiz""#)
    let unsafeSource = validTerm.replacingOccurrences(of: "https://example.com/s", with: "javascript:alert(1)")
    let data = termsJSON([#"{"id":1}"#, unknownKind, unsafeSource, validTerm].joined(separator: ","))
    #expect(try ContentDecoder.terms(data).count == 1)
}

@Test func rejectsUnsupportedSchemaVersion() {
    #expect(throws: (any Error).self) { try ContentDecoder.terms(Data(#"{"schema_version":2,"terms":[]}"#.utf8)) }
}

// MARK: - DayKey

@Test func dayKeyCrossesMonthYearAndLeapDay() {
    #expect(DayKey("2026-12-31")!.adding(days: 1) == DayKey("2027-01-01")!)
    #expect(DayKey("2028-02-28")!.adding(days: 1) == DayKey("2028-02-29")!)
    #expect(DayKey("2027-01-01")!.adding(days: -1) == DayKey("2026-12-31")!)
    #expect(DayKey("2026-02-30") == nil)
}

@Test(arguments: ["", "2026-1-01", "2026-13-01", "2026-12-00", "2026/12/23", "2026-12-23T00:00:00Z", "+026-12-23", "２０２６-12-23"])
func dayKeyRejectsOtherForms(text: String) {
    #expect(DayKey(text) == nil)
}

@Test func dayKeyCountsAndOrdersDays() {
    let start = DayKey("2026-12-23")!
    #expect(start.days(until: DayKey("2027-02-21")!) == 60)
    #expect(DayKey("2027-02-21")!.days(until: start) == -60)
    #expect(start < DayKey("2027-01-01")!)
    #expect(DayKey("2026-09-30")! < DayKey("2026-10-01")!)
    #expect(DayKey("2026-01-05")!.description == "2026-01-05")
}

@Test func dayKeyUsesTheGivenTimeZone() {
    // 2026-12-23T20:00:00Z は東京では翌日
    let date = Date(timeIntervalSince1970: 1_798_056_000)
    #expect(DayKey(date: date, timeZone: TimeZone(identifier: "UTC")!) == DayKey("2026-12-23"))
    #expect(DayKey(date: date, timeZone: TimeZone(identifier: "Asia/Tokyo")!) == DayKey("2026-12-24"))
}

@Test func dayKeyIsCodedAsString() throws {
    let data = try JSONEncoder().encode([DayKey("2026-12-23")!])
    #expect(String(decoding: data, as: UTF8.self) == #"["2026-12-23"]"#)
    #expect(try JSONDecoder().decode([DayKey].self, from: data) == [DayKey("2026-12-23")!])
}
