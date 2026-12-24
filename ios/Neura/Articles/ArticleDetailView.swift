import NeuraCore
import SwiftUI

/// 記事の画面。開くと既読になる。
@MainActor
struct ArticleDetailView: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model
    /// この記事に出る用語。
    @State private var terms: [Term] = []

    var body: some View {
        MarkdownView(
            source: article.article.body ?? "", emptyMessage: "この記事には本文がありません"
        ) {
            ArticleHeader(article: article)
            ArticleOverview(article: article.article)
            if let guide = article.article.oss { OSSGuideView(guide: guide) }
            SectionTitle("本文")
        } footer: {
            if !terms.isEmpty { ArticleTermList(terms: terms) }
            OriginalArticleButton(url: article.article.url)
        }
        .navigationTitle(article.article.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { FavoriteButton(articleID: article.id) }
        }
        .onAppear { model.markRead(article.id) }
        .task(id: model.contentVersion) { await findTerms() }
    }

    /// 本文が長いと時間がかかるので、画面の処理と分ける。
    private func findTerms() async {
        let matcher = model.matcher
        let article = article.article
        let found = await Task.detached(priority: .userInitiated) { matcher.terms(in: article) }.value
        if !Task.isCancelled { terms = found }
    }
}

@MainActor
private struct ArticleHeader: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(article.article.title)
                .font(.title2)
                .bold()
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("article-title")
            HStack(spacing: 8) {
                if let category = article.article.category { CategoryLabel(category: category) }
                Text("重要度 \(article.article.importance)/5").font(.caption)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(article.article.source)
                Text(article.deliveredOn.displayText(today: model.todayJST))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .textSelection(.enabled)
    }
}

/// 要約と要点。
@MainActor
private struct ArticleOverview: View {
    let article: Article

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("要約")
            Text(article.summary)
            Text("要約と本文はAIが作成").font(.caption).foregroundStyle(.secondary)
            if !article.keyPoints.isEmpty {
                SectionTitle("要点")
                ForEach(article.keyPoints.indices, id: \.self) { KeyPointRow(text: article.keyPoints[$0]) }
            }
        }
        .textSelection(.enabled)
    }
}

@MainActor
private struct KeyPointRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "・").accessibilityHidden(true)
            Text(text)
        }
    }
}

@MainActor
private struct ArticleTermList: View {
    let terms: [Term]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("この記事に出る用語")
            ForEach(terms) { ArticleTermRow(term: $0) }
        }
    }
}

@MainActor
private struct ArticleTermRow: View {
    let term: Term

    var body: some View {
        NavigationLink(value: AppRoute.term(term.id)) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(term.name).font(.headline)
                    Text(term.short).font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("term-\(term.id)")
    }
}

@MainActor
private struct OriginalArticleButton: View {
    /// 読み込むときに、`http` か `https` であることを確かめてある。
    let url: URL
    @State private var isPresented = false

    var body: some View {
        Button("元の記事を開く") { isPresented = true }
            .buttonStyle(.borderedProminent)
            .padding(.top, 8)
            .accessibilityIdentifier("open-original")
            .sheet(isPresented: $isPresented) { SafariView(url: url).ignoresSafeArea() }
    }
}
