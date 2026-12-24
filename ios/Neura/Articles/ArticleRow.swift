import NeuraCore
import SwiftUI

/// 記事1件の行。`appDestinations()` を付けた画面の中で使う。
@MainActor
struct ArticleRow: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model

    var body: some View {
        // リンクの中にボタンを入れると VoiceOver で選べないので、横に並べる
        HStack(spacing: 8) {
            NavigationLink(value: AppRoute.article(article.id)) {
                ArticleSummary(article: article.article, isRead: model.readArticles.contains(article.id))
            }
            .accessibilityIdentifier("article-\(article.id)")
            FavoriteButton(articleID: article.id).buttonStyle(.borderless)
        }
    }
}

@MainActor
private struct ArticleSummary: View {
    let article: Article
    let isRead: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(article.title)
                .font(.headline)
                .foregroundStyle(isRead ? .secondary : .primary)
            HStack(spacing: 8) {
                if let category = article.category { CategoryLabel(category: category) }
                // 薄い色だけでは分からないので、文字でも示す
                if isRead { Text("既読").font(.caption).foregroundStyle(.secondary) }
            }
            Text(article.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}
