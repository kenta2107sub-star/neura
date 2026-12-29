import NeuraCore
import SwiftUI

/// 用語の画面。
@MainActor
struct TermDetailView: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let term = model.term(id: termID) {
            TermDetailContent(term: term)
        } else {
            Group {
                if model.contentVersion == 0 {
                    // 端末に保存した内容を、まだ読み込んでいない
                    ProgressView("読み込み中")
                } else {
                    ContentUnavailableView("この用語は見つかりませんでした", systemImage: "character.book.closed")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.page)
        }
    }
}

@MainActor
private struct TermDetailContent: View {
    let term: Term
    @Environment(AppModel.self) private var model
    /// この用語が出た記事。調べ終わるまで `nil`。
    @State private var articles: [LibraryArticle]?
    @State private var page: WebPage?
    @Environment(\.pictureStyle) private var style

    var body: some View {
        let ground = Color(rgb: TermPictureHeader.top(TermField(field: term.field), style))
        ScrollView {
            VStack(spacing: 0) {
                TermPictureHeader(term: term)
                sections
                    .padding(EdgeInsets(top: 18, leading: 20, bottom: 30, trailing: 20))
                    .background { Palette.page }
            }
        }
        .groundBackdrop(ground)
        .groundBars(ground)
        // 上のバーは、ライトでも濃い色なので、時刻と題名を白くする
        .toolbarColorScheme(.dark, for: .navigationBar)
        // 地が見えている間だけ、上の指定が効く
        .toolbarBackground(.visible, for: .navigationBar)
        .whiteBackButton()
        .navigationTitle(term.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $page) { SafariView(url: $0.url).ignoresSafeArea() }
        .task(id: model.contentVersion) { await findArticles() }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 18) {
            TermTitle(term: term)
            TermReviewSection(termID: term.id)
            TermUseCases(term: term)
            TermExplanation(term: term)
            TermRelatedSection(terms: model.relatedTerms(to: term))
            TermArticleSection(articles: articles)
            TermSourceSection(sources: term.sources) { page = WebPage(url: $0) }
            if term.origin == .article, let url = term.sourceArticleURL {
                TermOriginSection(url: url) { page = WebPage(url: $0) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
