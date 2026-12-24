import NeuraCore
import SwiftUI

/// 用語の画面。
@MainActor
struct TermDetailView: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let term = model.term(id: termID) {
            TermDetailList(term: term)
        } else if model.contentVersion == 0 {
            // 端末に保存した内容を、まだ読み込んでいない
            ProgressView("読み込み中")
        } else {
            ContentUnavailableView("この用語は見つかりませんでした", systemImage: "character.book.closed")
        }
    }
}

@MainActor
private struct TermDetailList: View {
    let term: Term
    @Environment(AppModel.self) private var model
    /// この用語が出た記事。調べ終わるまで `nil`。
    @State private var articles: [LibraryArticle]?
    @State private var page: WebPage?

    var body: some View {
        List {
            TermHeader(term: term)
            TermExplanation(term: term)
            TermRelatedSection(terms: model.relatedTerms(to: term))
            TermArticleSection(articles: articles)
            TermSourceSection(sources: term.sources) { page = WebPage(url: $0) }
            if term.origin == .article, let url = term.sourceArticleURL {
                TermOriginSection(url: url) { page = WebPage(url: $0) }
            }
            TermReviewSection(termID: term.id)
        }
        .listStyle(.insetGrouped)
        .navigationTitle(term.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $page) { SafariView(url: $0.url).ignoresSafeArea() }
        .task(id: model.contentVersion) { await findArticles() }
    }

    /// 全記事の本文を調べるので、画面の処理と分ける。
    private func findArticles() async {
        let (matcher, library, term) = (model.matcher, model.library, term)
        let found = await Task.detached(priority: .userInitiated) { matcher.articles(for: term, in: library) }.value
        if !Task.isCancelled { articles = found }
    }
}

/// アプリの中で開く Web ページ。
private struct WebPage: Identifiable {
    let url: URL
    var id: URL { url }
}

/// 用語の画面の中の見出し。`Section` の `header` に使う。
@MainActor
struct TermSectionHeader: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        // 一覧の見出しの薄い色にしない
        SectionTitle(text).foregroundStyle(Color.primary)
    }
}

@MainActor
private struct TermHeader: View {
    let term: Term
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(term.name)
                    .font(.title2)
                    .bold()
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("term-title")
                if let fullName = term.fullName, !fullName.isEmpty { Text(fullName).font(.subheadline) }
                Text(term.field).font(.caption).foregroundStyle(.secondary)
                TermStatusLabel(status: model.status(of: term.id))
                AINote()
            }
        }
    }
}

/// 説明、表、使われる場面。
@MainActor
private struct TermExplanation: View {
    let term: Term

    var body: some View {
        Section { Text(term.short).textSelection(.enabled) } header: { TermSectionHeader("一言で") }
        Section { Text(term.detail).textSelection(.enabled) } header: { TermSectionHeader("もう少し詳しく") }
        if let table = term.table {
            Section { TermTableView(table: table) }
        }
        if !term.useCases.isEmpty {
            Section {
                Text("AIが考えた例").font(.caption).foregroundStyle(.secondary)
                ForEach(term.useCases.indices, id: \.self) { index in
                    Text(term.useCases[index]).textSelection(.enabled)
                }
            } header: {
                TermSectionHeader("使われる場面")
            }
        }
    }
}

@MainActor
private struct TermRelatedSection: View {
    let terms: [Term]

    var body: some View {
        if !terms.isEmpty {
            Section { ForEach(terms) { TermRow(term: $0) } } header: { TermSectionHeader("関連する用語") }
        }
    }
}

@MainActor
private struct TermArticleSection: View {
    /// 調べ終わるまで `nil`。
    let articles: [LibraryArticle]?

    var body: some View {
        if articles?.isEmpty != true {
            Section {
                if let articles {
                    ForEach(articles) { ArticleRow(article: $0) }
                } else {
                    Text("記事を調べています").foregroundStyle(.secondary)
                }
            } header: {
                TermSectionHeader("この用語が出た記事")
            }
        }
    }
}
