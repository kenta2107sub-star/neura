import Foundation

/// 一覧に出す記事。同じ URL の配信は、最新の1件にまとめてある。
public struct LibraryArticle: Identifiable, Sendable, Equatable {
    /// 正規化した URL。
    public let id: String
    public let article: Article
    public let deliveredOn: DayKey
    public let time: String
}

public enum ArticleFilter: Sendable, Hashable {
    case all
    case category(ArticleCategory)
    /// OSS の使い方がある記事。
    case oss
    case favorites

    /// 画面に並べる順。
    public static let choices: [ArticleFilter] = [
        .all, .category(.news), .category(.research), .category(.useCase), .category(.tool), .oss, .favorites,
    ]

    public var title: String {
        switch self {
        case .all: "すべて"
        case .category(let category): category.rawValue
        case .oss: "OSS"
        case .favorites: "お気に入り"
        }
    }
}

public struct ArticleLibrary: Sendable {
    /// 配信が新しい順。1回の配信の中は、ファイルの順。
    public let articles: [LibraryArticle]
    /// 日ごとの記事。新しい順。
    public let issues: [ArticleIssue]
    /// `articles` と同じ順。
    let texts: [SearchText]

    public init(digests: [Digest]) {
        var seen = Set<String>()
        var articles: [LibraryArticle] = []
        for digest in digests.sorted(by: { ($0.date, $0.time) > ($1.date, $1.time) }) {
            for article in digest.articles {
                let id = Self.key(for: article.url)
                guard seen.insert(id).inserted else { continue }
                articles.append(LibraryArticle(id: id, article: article, deliveredOn: digest.date, time: digest.time))
            }
        }
        self.articles = articles
        texts = articles.map { SearchText($0.article) }
        issues = Dictionary(grouping: articles, by: \.deliveredOn)
            .sorted { $0.key > $1.key }
            .compactMap { ArticleIssue(day: $0.key, articles: $0.value) }
    }

    public func article(id: String) -> LibraryArticle? {
        articles.first { $0.id == id }
    }

    public func article(url: URL) -> LibraryArticle? {
        article(id: Self.key(for: url))
    }

    /// 空白で区切った語を、すべて含む記事を返す。
    public func search(_ query: String, filter: ArticleFilter, favorites: Set<String>) -> [LibraryArticle] {
        let words = SearchText.words(in: query)
        return zip(articles, texts).compactMap { item, text in
            let selected = switch filter {
            case .all: true
            case .category(let category): item.article.category == category
            case .oss: item.article.oss != nil
            case .favorites: favorites.contains(item.id)
            }
            return selected && words.allSatisfy { SearchText.contains($0, in: text.folded) } ? item : nil
        }
    }

    /// `jst` の日の記事。なければ、記事がある最新の日の記事を返す。
    public func today(jst: DayKey) -> (day: DayKey, isToday: Bool, articles: [LibraryArticle])? {
        guard let latest = articles.first?.deliveredOn else { return nil }
        let day = articles.contains { $0.deliveredOn == jst } ? jst : latest
        return (day, day == jst, articles.filter { $0.deliveredOn == day })
    }

    /// パスの末尾の `/` だけが違う URL を、同じ記事とする。クエリは残す。
    public static func key(for url: URL) -> String {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url.absoluteString }
        // 1文字ずつ書き戻すと、`/` が大量に続く URL で止まる
        let path = parts.percentEncodedPath
        if path.hasSuffix("/") {
            parts.percentEncodedPath = path.lastIndex { $0 != "/" }.map { String(path[...$0]) } ?? ""
        }
        return parts.string ?? url.absoluteString
    }
}
