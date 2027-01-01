import Foundation
import NeuraCore

// MARK: - 実データ

let dataDirectory: URL = {
    // ios/NeuraCore/Tests/NeuraCoreTests/TestSupport.swift から5つ上がリポジトリの直下
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { url.deleteLastPathComponent() }
    return url.appendingPathComponent("docs/data")
}()

func realDataFiles(prefix: String) throws -> [URL] {
    try FileManager.default
        .contentsOfDirectory(at: dataDirectory, includingPropertiesForKeys: nil)
        .filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "json" }
}

func realDigests() throws -> [Digest] {
    try realDataFiles(prefix: "2")
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
        .map { try ContentDecoder.digest(Data(contentsOf: $0)) }
}

// MARK: - 値の組み立て
// Article などは JSON からしか作れないため、テストでも JSON を経由する。

func makeArticle(
    _ url: String = "https://example.com/a", title: String = "題", summary: String = "要約",
    keyPoints: [String] = [], body: String? = nil, category: ArticleCategory? = nil, oss: Bool = false,
    importance: Int = 3
) throws -> Article {
    var object: [String: Any] = [
        "url": url, "title_ja": title, "summary_ja": summary, "key_points": keyPoints,
        "importance": importance, "source": "test",
    ]
    object["translation_ja"] = body
    object["category"] = category?.rawValue
    if oss {
        object["oss"] = ["repo": "owner/name", "what": "できること", "source_url": "https://github.com/owner/name"]
    }
    return try JSONDecoder().decode(Article.self, from: JSONSerialization.data(withJSONObject: object))
}

func makeDigest(_ date: String, _ articles: [Article]) throws -> Digest {
    try makeDigest(date, "19:00", articles)
}

func makeDigest(_ date: String, _ time: String, _ articles: [Article]) throws -> Digest {
    let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(articles))
    let object: [String: Any] = ["date": date, "time": time, "articles": encoded]
    return try ContentDecoder.digest(JSONSerialization.data(withJSONObject: object))
}

func makeTerm(
    _ name: String, fullName: String? = nil, aliases: [String] = [], field: String = "分野",
    origin: TermOrigin = .base, order: Int? = nil, short: String = "一言", detail: String = "詳しい説明",
    addedAt: String = "2026-12-23"
) throws -> Term {
    var term: [String: Any] = [
        "id": name, "name": name, "aliases": aliases, "field": field, "kind": "term", "origin": origin.rawValue,
        "short": short, "detail": detail, "sources": [Any](), "added_at": addedAt,
    ]
    term["full_name"] = fullName
    term["order"] = order
    let data = try JSONSerialization.data(withJSONObject: ["schema_version": 1, "terms": [term]])
    return try ContentDecoder.terms(data)[0]
}

// MARK: - 端末内の保存

/// 使い終わったら消す、まだ作られていないフォルダを持つ保存先。
func withStore(_ body: (ContentStore, URL) throws -> Void) throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    try body(ContentStore(directory: directory), directory)
}

func withStore(_ body: (ContentStore, URL) async throws -> Void) async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    try await body(ContentStore(directory: directory), directory)
}

private func temporaryDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("neura-\(UUID().uuidString)")
}

func digestData(_ date: String) -> Data {
    Data(#"{"date":"\#(date)","time":"19:00","articles":[]}"#.utf8)
}

/// `day` がなければ、ファイル名の先頭を日付にする。
func indexData(_ files: [String], day: String? = nil) -> Data {
    let entries = files.map {
        #"{"file":"\#($0)","date":"\#(day ?? String($0.prefix(10)))","time":"19:00","count":0}"#
    }
    return Data(#"{"digests":[\#(entries.joined(separator: ","))]}"#.utf8)
}

func termsData(_ names: [String]) -> Data {
    let terms = names.map {
        #"{"id":"\#($0)","name":"\#($0)","field":"分野","kind":"term","origin":"base","short":"一言","#
            + #""detail":"詳しい説明","sources":[],"added_at":"2026-12-23"}"#
    }
    return Data(#"{"schema_version":1,"terms":[\#(terms.joined(separator: ","))]}"#.utf8)
}
