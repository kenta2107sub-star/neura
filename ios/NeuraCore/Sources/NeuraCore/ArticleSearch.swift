import Foundation
import Observation

/// 「記事」の一覧の条件。同じ値なら、結果も同じになる。
public struct ArticleQuery: Sendable, Equatable {
    public let text: String
    public let filter: ArticleFilter
    /// お気に入りで絞り込むとき以外は空。
    public let favorites: Set<String>
    /// `AppModel.contentVersion`。
    public let contentVersion: Int

    public init(text: String, filter: ArticleFilter, favorites: Set<String>, contentVersion: Int) {
        self.text = text
        self.filter = filter
        self.favorites = filter == .favorites ? favorites : []
        self.contentVersion = contentVersion
    }
}

/// 同じ日に配信された記事。
public struct ArticleSection: Identifiable, Sendable, Equatable {
    public let day: DayKey
    public let articles: [LibraryArticle]
    public var id: DayKey { day }
}

/// 「記事」の一覧に出す結果。全文を調べるので、画面の処理と分けて探す。
@MainActor @Observable public final class ArticleSearch {
    /// 配信日ごとの結果。まだ一度も探していなければ `nil`。次の結果が出るまで、前の結果を残す。
    public private(set) var sections: [ArticleSection]?

    /// `sections` の条件。
    private var shown: ArticleQuery?
    @ObservationIgnored private var runCount = 0
    private let debounce: Duration

    /// `debounce` は、文字の入力が落ち着くまで待つ時間。
    public init(debounce: Duration = .milliseconds(250)) {
        self.debounce = debounce
    }

    /// 今の内容を探して、何も見つからなかったか。古い内容の結果しかないときは `false`。
    public func foundNothing(contentVersion: Int) -> Bool {
        sections?.isEmpty == true && shown?.contentVersion == contentVersion
    }

    /// 取り消されたときと、後から別の条件で呼ばれたときは、結果を変えない。
    public func run(_ query: ArticleQuery, in library: ArticleLibrary) async {
        runCount += 1
        let current = runCount
        guard query != shown else { return }
        if let shown, !query.text.isEmpty, query.text != shown.text {
            do { try await Task.sleep(for: debounce) } catch { return }
        }
        guard current == runCount else { return }
        let found = await Task.detached(priority: .userInitiated) { Self.sections(query, in: library) }.value
        guard current == runCount, !Task.isCancelled else { return }
        sections = found
        shown = query
    }

    nonisolated private static func sections(_ query: ArticleQuery, in library: ArticleLibrary) -> [ArticleSection] {
        let found = library.search(query.text, filter: query.filter, favorites: query.favorites)
        return Dictionary(grouping: found, by: \.deliveredOn)
            .sorted { $0.key > $1.key }
            .map { ArticleSection(day: $0.key, articles: $0.value) }
    }
}
