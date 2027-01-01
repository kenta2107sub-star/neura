/// 1日分の記事。一番重要な1本を表紙にする。
public struct ArticleIssue: Identifiable, Sendable, Equatable {
    public let day: DayKey
    public let cover: LibraryArticle
    /// 表紙のほかの記事。重要度の高い順。
    public let others: [LibraryArticle]
    public var id: DayKey { day }

    /// 記事がなければ `nil`。重要度が同じなら、元の並びで先のものを前にする。
    public init?(day: DayKey, articles: [LibraryArticle]) {
        let sorted = articles.enumerated()
            .sorted { ($1.element.article.importance, $0.offset) < ($0.element.article.importance, $1.offset) }
            .map(\.element)
        guard let cover = sorted.first else { return nil }
        self.day = day
        self.cover = cover
        others = Array(sorted.dropFirst())
    }

    /// 「水曜の4本」。
    public var countText: String { "\(day.weekdayText)曜の\(others.count + 1)本" }
}

/// 要点の中の、大きく見せる数値。
public struct KeyFigure: Sendable, Equatable {
    /// `Article.keyPoints` の番号。
    public let index: Int
    /// 「90%」のような数値。
    public let number: String
}

extension Article {
    /// 要点を上から見て、最初に出る数値。なければ `nil`。
    public var keyFigure: KeyFigure? {
        for (index, point) in keyPoints.enumerated() {
            if let range = TextEmphasis.numberRanges(in: point).first {
                return KeyFigure(index: index, number: String(Array(point)[range]))
            }
        }
        return nil
    }
}
