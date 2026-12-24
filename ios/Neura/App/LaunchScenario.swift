import Foundation
import NeuraCore

/// 起動引数 `-uiTesting <場面名>` で使う、固定のデータと日時。
enum LaunchScenario: String {
    /// `Fixtures` の内容があり、記録はない。
    case standard
    /// 21万字の本文を持つ記事がある。
    case longArticle
    /// 保存した内容がなく、通信もできない。
    case offline
    /// 記事はあるが、用語はまだ公開されていない。
    case emptyGlossary
    /// 記事はあるが、用語を取得できない。
    case failedTerms
    /// `standard` の3語すべてを、前の日に覚え始めた。
    case review
    /// 内容は `standard` と同じで、通知が許可されない。
    case notificationsDenied

    static func requested(in arguments: [String]) -> LaunchScenario? {
        guard let flag = arguments.firstIndex(of: "-uiTesting") else { return nil }
        let name = arguments.dropFirst(flag + 1).first ?? ""
        guard let scenario = LaunchScenario(rawValue: name) else {
            // 場面名を間違えたときに、本物の記録を使わないようにする
            fatalError("unknown scene: \(name)")
        }
        return scenario
    }

    /// 記録を `records`（なければメモリ）に、取得した内容を `directory` に置く。日付は 2026-12-23 の `daysLater` 日後。
    @MainActor func makeModel(
        records: (any RecordStoring)? = nil, directory: URL = LaunchScenario.newDirectory(),
        daysLater: Int = 0
    ) -> AppModel {
        let store = ContentStore(directory: directory)
        // 2026-12-23 12:00 JST
        let noon = Date(timeIntervalSince1970: 1_797_994_800 + Double(daysLater) * 86_400)
        return AppModel(
            records: records ?? InMemoryRecordStore(), store: store,
            sync: ContentSync(store: store, client: FixtureClient(scenario: self), baseURL: URL(fileURLWithPath: "/")),
            deviceTimeZone: { TimeZone(identifier: "Asia/Tokyo")! }, now: { noon })
    }

    /// この場面の始まりの記録を、空の `records` に加える。
    @MainActor func prepare(_ records: any RecordStoring) throws {
        guard self == .review else { return }
        for termID in ["rag", "llm-slm", "moe"] {
            try records.startReview(termID, on: DayKey("2026-12-22")!)
        }
    }

    private static func newDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("uiTesting-\(UUID().uuidString)", isDirectory: true)
    }
}

/// アプリに入れた `Fixtures/fixture-<名前>.json` を、サーバーの応答として返す。
struct FixtureClient: HTTPClient {
    let scenario: LaunchScenario

    func get(_ url: URL, etag: String?) async throws -> HTTPResult {
        if scenario == .offline { throw URLError(.notConnectedToInternet) }
        let name = url.deletingPathExtension().lastPathComponent
        if scenario == .longArticle, name == "2026-12-22_19" {
            return HTTPResult(status: 200, data: try LongArticle.digest(), etag: nil)
        }
        if scenario == .emptyGlossary, name == "terms" {
            return HTTPResult(status: 404, data: Data(), etag: nil)
        }
        if scenario == .failedTerms, name == "terms" {
            return HTTPResult(status: 500, data: Data(), etag: nil)
        }
        guard let file = Bundle.main.url(forResource: "fixture-\(name)", withExtension: "json") else {
            return HTTPResult(status: 404, data: Data(), etag: nil)
        }
        return HTTPResult(status: 200, data: try Data(contentsOf: file), etag: nil)
    }
}

/// 実データで一番長い本文（約21万字）と同じ大きさの記事。大きなファイルを入れないように、その場で作る。
private enum LongArticle {
    static func digest() throws -> Data {
        let article: [String: Any] = [
            "url": "https://example.com/articles/very-long", "title_ja": "とても長い記事",
            "summary_ja": "本文が約21万字ある記事です。", "key_points": ["本文が長い"], "translation_ja": body,
            "category": "ツール", "importance": 3, "source": "Example Blog",
        ]
        return try JSONSerialization.data(
            withJSONObject: ["date": "2026-12-22", "time": "19:00", "articles": [article]])
    }

    /// 前半は見出しやリストがある文章、後半は改行のない1つの長い段落。
    private static var body: String {
        let sentence = "RAG は、**関係する文書**を探してから答える方法です。"
        let section = """
            ## 見出し

            \(String(repeating: sentence, count: 10))

            - 項目1
            - `code` を含む項目

            ```
            pip install example
            ```


            """
        return "長い本文の先頭です。\n\n" + String(repeating: section, count: 105_000 / section.count + 1)
            + String(repeating: sentence, count: 105_000 / sentence.count + 1)
    }
}
