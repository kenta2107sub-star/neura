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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            // 大きな文字では、題名の幅を残す。分類は下の文字でも分かる
            if !typeSize.isAccessibilitySize { CategoryTile(category: article.category) }
            VStack(alignment: .leading, spacing: 4) {
                Text(article.title)
                    .font(.headline)
                    .foregroundStyle(isRead ? Palette.note : Palette.ink)
                Text(article.summary)
                    .font(.subheadline)
                    .foregroundStyle(Palette.note)
                    .lineLimit(2)
                if !details.isEmpty {
                    Text(details).font(.caption).foregroundStyle(Palette.note)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }

    /// 既読は、薄い色だけでは分からないので、文字でも示す。
    private var details: String {
        [article.category?.rawValue, isRead ? "既読" : nil].compactMap { $0 }.joined(separator: "、")
    }
}
