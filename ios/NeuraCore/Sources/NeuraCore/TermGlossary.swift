/// 同じ分野の用語。
public struct TermSection: Identifiable, Sendable, Equatable {
    public let field: String
    public let terms: [Term]
    public var id: String { field }
}

/// 「用語」の一覧。並べ替えと、検索に使う文字列の変換は、作るときに一度だけ行う。
public struct TermGlossary: Sendable {
    /// 分野を並べる順。
    private static let fields = [
        "AIの基礎", "RAG・データ", "エージェント・開発ツール", "設計・開発手法", "製造・材料", "ロボット・現場",
    ]

    private let sections: [(field: String, entries: [Entry])]

    private struct Entry: Sendable {
        let term: Term
        let text: [UInt8]
    }

    public init(terms: [Term]) {
        sections = Dictionary(grouping: terms, by: \.field)
            // 知らない分野は、最後に名前の順で並べる
            .map { (rank: Self.fields.firstIndex(of: $0.key) ?? Self.fields.count, field: $0.key, terms: $0.value) }
            .sorted { ($0.rank, $0.field) < ($1.rank, $1.field) }
            .map { section in
                let base = section.terms.filter { $0.origin == .base }.sorted(by: Term.precedes)
                let added = section.terms.filter { $0.origin == .article }.sorted(by: Term.precedes)
                return (section.field, (base + added).map { Entry(term: $0, text: Self.searchText(of: $0)) })
            }
    }

    /// 空白で区切った語を、すべて含む用語を返す。名前、正式名称、別名、説明を調べる。該当がない分野は含まない。
    public func sections(matching query: String) -> [TermSection] {
        let words = SearchText.words(in: query)
        return sections.compactMap { section in
            let found = section.entries
                .filter { entry in words.allSatisfy { SearchText.contains($0, in: entry.text) } }
                .map(\.term)
            return found.isEmpty ? nil : TermSection(field: section.field, terms: found)
        }
    }

    private static func searchText(of term: Term) -> [UInt8] {
        // 改行でつなぎ、2つの項目にまたがる一致を防ぐ
        let parts = [term.name, term.fullName ?? ""] + term.aliases + [term.short, term.detail]
        return SearchText.bytes(parts.joined(separator: "\n"), ignoringCase: true)
    }
}

extension Term {
    /// 同じ `origin` の用語を並べる順。基礎リストは `order` の順、記事の用語は新しい順。同じなら `id` の順。
    static func precedes(_ a: Term, _ b: Term) -> Bool {
        switch a.origin {
        // `order` がない用語は後にする
        case .base: (a.order ?? .max, a.id) < (b.order ?? .max, b.id)
        case .article: a.addedAt == b.addedAt ? a.id < b.id : a.addedAt > b.addedAt
        }
    }
}

extension TermTable {
    /// 1行を読み上げるための文面。欄ごとに列の名前を付ける。
    public func spokenText(of row: [String]) -> String {
        zip(columns, row)
            .filter { !$0.1.isEmpty }
            .map { name, value in name.isEmpty ? value : "\(name): \(value)" }
            .joined(separator: "、")
    }
}
