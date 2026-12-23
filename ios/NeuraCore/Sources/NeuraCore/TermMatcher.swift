import Foundation

/// 記事に出る用語を、名前と別名から調べる。
public struct TermMatcher: Sendable {
    private let entries: [(term: Term, names: [Name])]

    public init(terms: [Term]) {
        entries = terms.map { ($0, Self.names(of: $0)) }
    }

    /// 記事に出る用語を、`init` に渡した順で返す。
    public func terms(in article: Article) -> [Term] {
        let text = SearchText(article)
        return entries.filter { entry in entry.names.contains { $0.appears(in: text) } }.map(\.term)
    }

    /// 用語が出る記事を、新しい順に `limit` 件まで返す。
    public func articles(for term: Term, in library: ArticleLibrary, limit: Int = 10) -> [LibraryArticle] {
        guard limit > 0 else { return [] }
        let names = Self.names(of: term)
        let found = zip(library.articles, library.texts).lazy
            .filter { _, text in names.contains { $0.appears(in: text) } }
            .map(\.0)
        return Array(found.prefix(limit))
    }

    private static func names(of term: Term) -> [Name] {
        ([term.name, term.fullName ?? ""] + term.aliases).compactMap(Name.init)
    }

    private struct Name: Sendable {
        let bytes: [UInt8]
        let isCaseSensitive: Bool
        let needsWordBoundary: Bool

        /// 空白だけの名前は、どの記事にも一致させないため `nil` にする。
        init?(_ text: String) {
            let cased = String(decoding: SearchText.bytes(text, ignoringCase: false), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cased.isEmpty else { return nil }
            // 日本語などを含む名前は、文章の中のどこでも一致させる
            needsWordBoundary = cased.allSatisfy { $0.isASCII || !$0.isLetter }
            // RAG のような略語は、rag などの普通の語と区別する
            isCaseSensitive = needsWordBoundary
                && cased.count(where: \.isLetter) >= 2 && !cased.contains(where: \.isLowercase)
            bytes = SearchText.bytes(cased, ignoringCase: !isCaseSensitive)
        }

        func appears(in text: SearchText) -> Bool {
            SearchText.contains(bytes, in: isCaseSensitive ? text.cased : text.folded, wholeWord: needsWordBoundary)
        }
    }
}
