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
    keyPoints: [String] = [], body: String? = nil, category: ArticleCategory? = nil, oss: Bool = false
) throws -> Article {
    var object: [String: Any] = [
        "url": url, "title_ja": title, "summary_ja": summary, "key_points": keyPoints,
        "importance": 3, "source": "test",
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

func makeTerm(_ name: String, fullName: String? = nil, aliases: [String] = []) throws -> Term {
    var term: [String: Any] = [
        "id": name, "name": name, "aliases": aliases, "field": "分野", "kind": "term", "origin": "base",
        "short": "一言", "detail": "詳しい説明", "sources": [Any](), "added_at": "2026-12-23",
    ]
    term["full_name"] = fullName
    let data = try JSONSerialization.data(withJSONObject: ["schema_version": 1, "terms": [term]])
    return try ContentDecoder.terms(data)[0]
}
