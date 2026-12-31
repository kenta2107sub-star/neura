import Foundation

// MARK: - 記事

// Apple の ObjectiveC モジュールにも Category があるため、この名前にする。
public enum ArticleCategory: String, Codable, Sendable {
    case news = "ニュース"
    case research = "研究"
    case useCase = "活用事例"
    case tool = "ツール"
}

public struct Article: Codable, Sendable, Equatable {
    public let url: URL
    public let title: String
    public let summary: String
    public let keyPoints: [String]
    public let body: String?
    public let category: ArticleCategory?
    public let importance: Int
    public let source: String
    public let publishedAt: Date?
    public let oss: OSSGuide?

    private enum CodingKeys: String, CodingKey {
        case url, category, importance, source, oss
        case title = "title_ja"
        case summary = "summary_ja"
        case keyPoints = "key_points"
        case body = "translation_ja"
        case publishedAt = "published_at"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        url = try values.decodeWebURL(forKey: .url)
        title = shortened(try values.decode(String.self, forKey: .title))
        summary = try values.decode(String.self, forKey: .summary)
        keyPoints = try values.decodeIfPresent([String].self, forKey: .keyPoints) ?? []
        let text = try values.decodeIfPresent(String.self, forKey: .body)
        body = text?.isEmpty == true ? nil : text
        category = try values.decodeIfPresent(String.self, forKey: .category).flatMap(ArticleCategory.init(rawValue:))
        importance = try values.decode(Int.self, forKey: .importance)
        source = try values.decode(String.self, forKey: .source)
        publishedAt = try values.decodeIfPresent(String.self, forKey: .publishedAt).flatMap(parseTimestamp)
        // 使い方が壊れていても、記事は読めるようにする
        oss = (try? values.decodeIfPresent(OSSGuide.self, forKey: .oss)) ?? nil
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(url.absoluteString, forKey: .url)
        try values.encode(title, forKey: .title)
        try values.encode(summary, forKey: .summary)
        try values.encode(keyPoints, forKey: .keyPoints)
        try values.encodeIfPresent(body, forKey: .body)
        try values.encodeIfPresent(category, forKey: .category)
        try values.encode(importance, forKey: .importance)
        try values.encode(source, forKey: .source)
        try values.encodeIfPresent(publishedAt?.formatted(.iso8601), forKey: .publishedAt)
        try values.encodeIfPresent(oss, forKey: .oss)
    }
}

public struct OSSGuide: Codable, Sendable, Equatable {
    public let repo: String
    public let what: String
    public let install: [String]
    public let examples: [OSSExample]
    public let license: String?
    public let sourceURL: URL

    private enum CodingKeys: String, CodingKey {
        case repo, what, install, examples, license
        case sourceURL = "source_url"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        repo = try values.decode(String.self, forKey: .repo)
        what = try values.decode(String.self, forKey: .what)
        install = try values.decodeIfPresent([String].self, forKey: .install) ?? []
        examples = try values.decodeIfPresent([OSSExample].self, forKey: .examples) ?? []
        license = try values.decodeIfPresent(String.self, forKey: .license)
        sourceURL = try values.decodeWebURL(forKey: .sourceURL)
    }

    public var licenseText: String {
        guard let license, !license.allSatisfy(\.isWhitespace) else { return "ライセンス未確認" }
        return license
    }
}

public struct OSSExample: Codable, Sendable, Equatable {
    public let description: String
    public let code: String

    public init(description: String, code: String) {
        self.description = description
        self.code = code
    }
}

// MARK: - 配信

public struct Digest: Decodable, Sendable, Equatable {
    public let date: DayKey
    public let time: String
    public let articles: [Article]

    private enum CodingKeys: String, CodingKey {
        case date, time, articles
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        date = try values.decode(DayKey.self, forKey: .date)
        time = try values.decode(String.self, forKey: .time)
        articles = try values.decodeSkippingBroken(Article.self, forKey: .articles)
    }
}

public struct DigestEntry: Decodable, Sendable, Equatable {
    public let file: String
    public let date: DayKey
    public let time: String
    public let count: Int

    public init(file: String, date: DayKey, time: String, count: Int) {
        self.file = file
        self.date = date
        self.time = time
        self.count = count
    }
}

// MARK: - 用語

public enum TermKind: String, Decodable, Sendable {
    case term, comparison, methods
}

public enum TermOrigin: String, Codable, Sendable {
    case base, article
}

public struct TermTable: Decodable, Sendable, Equatable {
    public let columns: [String]
    public let rows: [[String]]

    public init(columns: [String], rows: [[String]]) {
        self.columns = columns
        self.rows = rows
    }
}

public struct TermSource: Decodable, Sendable, Equatable {
    public let title: String
    public let url: URL
    public let retrievedAt: DayKey

    private enum CodingKeys: String, CodingKey {
        case title, url
        case retrievedAt = "retrieved_at"
    }

    public init(title: String, url: URL, retrievedAt: DayKey) {
        self.title = title
        self.url = url
        self.retrievedAt = retrievedAt
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        title = shortened(try values.decode(String.self, forKey: .title))
        url = try values.decodeWebURL(forKey: .url)
        retrievedAt = try values.decode(DayKey.self, forKey: .retrievedAt)
    }
}

public struct Term: Identifiable, Decodable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let fullName: String?
    public let aliases: [String]
    public let field: String
    public let kind: TermKind
    public let origin: TermOrigin
    public let order: Int?
    public let short: String
    public let detail: String
    public let useCases: [String]
    public let table: TermTable?
    public let relatedIDs: [String]
    public let sourceArticleURL: URL?
    public let sources: [TermSource]
    public let addedAt: DayKey

    private enum CodingKeys: String, CodingKey {
        case id, name, aliases, field, kind, origin, order, short, detail, table, sources
        case fullName = "full_name"
        case useCases = "use_cases"
        case relatedIDs = "related_ids"
        case sourceArticleURL = "source_article_url"
        case addedAt = "added_at"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        fullName = try values.decodeIfPresent(String.self, forKey: .fullName)
        aliases = try values.decodeIfPresent([String].self, forKey: .aliases) ?? []
        field = try values.decode(String.self, forKey: .field)
        kind = try values.decode(TermKind.self, forKey: .kind)
        origin = try values.decode(TermOrigin.self, forKey: .origin)
        order = try values.decodeIfPresent(Int.self, forKey: .order)
        short = try values.decode(String.self, forKey: .short)
        detail = try values.decode(String.self, forKey: .detail)
        useCases = try values.decodeIfPresent([String].self, forKey: .useCases) ?? []
        table = try values.decodeIfPresent(TermTable.self, forKey: .table)
        relatedIDs = try values.decodeIfPresent([String].self, forKey: .relatedIDs) ?? []
        sourceArticleURL = try values.decodeIfPresent(String.self, forKey: .sourceArticleURL).flatMap(webURL)
        sources = try values.decode([TermSource].self, forKey: .sources)
        addedAt = try values.decode(DayKey.self, forKey: .addedAt)
    }
}

// MARK: - 読み込み

/// GitHub 上の JSON を読み込む。読めない記事や用語は、その1件だけを飛ばす。
public enum ContentDecoder {
    public static func digest(_ data: Data) throws -> Digest {
        try JSONDecoder().decode(Digest.self, from: data)
    }

    public static func index(_ data: Data) throws -> [DigestEntry] {
        try JSONDecoder().decode(IndexFile.self, from: data).digests.compactMap(\.value)
    }

    /// `schema_version` が 1 でなければ、ファイル全体を読み込まない。
    public static func terms(_ data: Data) throws -> [Term] {
        let version = try JSONDecoder().decode(SchemaHeader.self, from: data).schema_version
        guard version == 1 else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: [], debugDescription: "unsupported schema_version \(version)"))
        }
        return try JSONDecoder().decode(TermsFile.self, from: data).terms.compactMap(\.value)
    }

    private struct IndexFile: Decodable { let digests: [Lenient<DigestEntry>] }
    private struct SchemaHeader: Decodable { let schema_version: Int }
    private struct TermsFile: Decodable { let terms: [Lenient<Term>] }
}

/// 配列の1要素。読めなければ `nil` にして、残りの要素の読み込みを続ける。
private struct Lenient<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

extension URL {
    /// ホスト名がある `http` か `https` の URL か。アプリはこれだけを開く。
    public var isWeb: Bool {
        guard let scheme = scheme?.lowercased(), scheme == "http" || scheme == "https" else { return false }
        return host()?.isEmpty == false
    }
}

/// 外から来る URL の長さの上限（バイト）。配信した記事で一番長いものは197バイト（2026-12-30）。
private let maxURLLength = 2048

private func webURL(_ text: String) -> URL? {
    guard text.utf8.count <= maxURLLength else { return nil }
    guard let url = URL(string: text), url.isWeb else { return nil }
    // `HTTPS://` のままでは、アプリの中のブラウザが受け付けないことがある
    guard let scheme = url.scheme, scheme != scheme.lowercased() else { return url }
    var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
    parts?.scheme = scheme.lowercased()
    return parts?.url
}

/// 外から来る題名の長さの上限。公開中で一番長いものは、記事が44文字、出典が108文字（2026-12-30）。
private let maxTitleLength = 200

/// 長すぎる題名を縮める。1文字に重ねた記号も数えるため、`Character` ではなく Unicode の符号で数える。
private func shortened(_ title: String) -> String {
    let scalars = title.unicodeScalars
    guard scalars.count > maxTitleLength else { return title }
    return String(String.UnicodeScalarView(scalars.prefix(maxTitleLength - 1))) + "…"
}

private func parseTimestamp(_ text: String) -> Date? {
    (try? Date(text, strategy: .iso8601))
        ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
}

private extension KeyedDecodingContainer {
    func decodeWebURL(forKey key: Key) throws -> URL {
        guard let url = webURL(try decode(String.self, forKey: key)) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "not an http(s) URL")
        }
        return url
    }

    func decodeSkippingBroken<Value: Decodable>(_ type: Value.Type, forKey key: Key) throws -> [Value] {
        try decode([Lenient<Value>].self, forKey: key).compactMap(\.value)
    }
}
