import Foundation
import NeuraCore

/// 1つの文章の中の、用語のリンクと、太字にする数値の位置。
struct TextMarks: Equatable, Sendable {
    var terms: [TermMention] = []
    var numbers: [Range<Int>] = []
}

/// 本文の行ごとの印。長い本文では時間がかかるので、画面の処理と分けて作る。
struct ReadingMarks: Equatable, Sendable {
    private var marks: [ReadingRow.ID: [TextMarks]] = [:]

    init() {}

    init(rows: [ReadingRow], matcher: TermMatcher) {
        let sources = rows.flatMap { row in Self.texts(of: row.content).map { (row: row.id, text: $0) } }
        let texts = sources.map { InlineText.searchable($0.text) }
        let mentions = matcher.firstMentions(in: texts)
        for (index, source) in sources.enumerated() {
            marks[source.row, default: []].append(
                TextMarks(terms: mentions[index], numbers: TextEmphasis.numberRanges(in: texts[index])))
        }
    }

    /// 行の中の文章ごとの印。並びは `texts(of:)` と同じ。まだ作っていなければ空。
    subscript(row: ReadingRow.ID) -> [TextMarks] { marks[row] ?? [] }

    /// 印を付ける文章。リストは、項目ごとに見出しと説明の2つにする。見出し、表、コードには付けない。
    private static func texts(of content: ReadingRow.Content) -> [String] {
        switch content {
        case .paragraph(let text), .quote(let text): [text]
        case .list(let items): items.flatMap { [$0.title ?? "", $0.text] }
        case .chapter, .subheading, .code, .table, .divider: []
        }
    }
}

/// 本文の中の用語を押したときのリンク。アプリの中だけで使い、外から開く URL としては登録しない。
enum TermLink {
    private static let prefix = "neura-term://"
    private static let allowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func url(for termID: String) -> URL? {
        termID.addingPercentEncoding(withAllowedCharacters: allowed).flatMap { URL(string: prefix + $0) }
    }

    /// 用語のリンクでなければ `nil`。
    static func termID(of url: URL) -> String? {
        let text = url.absoluteString
        guard text.hasPrefix(prefix) else { return nil }
        return String(text.dropFirst(prefix.count)).removingPercentEncoding
    }
}
