import NeuraCore
import SwiftUI

/// 表紙の1本。押すと記事を開く。`appDestinations()` を付けた画面の中で使う。
@MainActor
struct CoverStory: View {
    enum Style {
        /// 画面の上半分を使う。絵を `topInset` だけ上に広げる。
        case latest(topInset: CGFloat)
        /// 角の丸い、低い表紙。
        case past
    }

    let article: LibraryArticle
    let style: Style
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationLink(value: AppRoute.article(article.id)) {
            switch style {
            case .latest(let topInset):
                CoverText(article: article, isLarge: true)
                    .frame(maxWidth: .infinity, minHeight: 400, alignment: .bottomLeading)
                    .background {
                        CoverArt(article: article.article, focus: UnitPoint(x: 0.56, y: 0.42))
                            .bottomShade()
                            .overlay(alignment: .top) { BarShade().frame(height: topInset + 24) }
                            .padding(.top, -topInset)
                    }
                    .contentShape(Rectangle())
            case .past:
                CoverText(article: article, isLarge: false)
                    .frame(maxWidth: .infinity, minHeight: 230, alignment: .bottomLeading)
                    .background {
                        CoverArt(article: article.article, focus: UnitPoint(x: 0.6, y: 0.36)).bottomShade()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .contentShape(RoundedRectangle(cornerRadius: 20))
            }
        }
        .buttonStyle(.plain)
        .articleLink(article, in: model)
    }
}

@MainActor
private struct CoverText: View {
    let article: LibraryArticle
    let isLarge: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var largeSize: CGFloat = 36
    @ScaledMetric(relativeTo: .title2) private var smallSize: CGFloat = 23

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                CategoryChip(category: article.article.category)
                StoryMarks(articleID: article.id)
            }
            Text(article.article.title)
                .font(.system(size: isLarge ? largeSize : smallSize, weight: .heavy))
                .lineSpacing(3)
            if let point = article.article.keyPoints.first {
                Text(point).font(.callout.weight(.medium)).lineSpacing(4).foregroundStyle(.white.opacity(0.85))
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .padding(20)
    }
}

/// 分類の名前。色の上の文字は黒にする。
@MainActor
struct CategoryChip: View {
    let category: ArticleCategory?

    var body: some View {
        if let category {
            CategoryLabel(category: category)
                .font(.footnote.bold())
                .foregroundStyle(.black)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(CategoryTone(category).color, in: Capsule())
        }
    }
}

/// お気に入りと既読の印。
@MainActor
struct StoryMarks: View {
    let articleID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 6) {
            if model.favorites.contains(articleID) { Image(systemName: "star.fill") }
            if model.readArticles.contains(articleID) { Text("既読") }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white.opacity(0.8))
    }
}

extension View {
    /// 記事を開くリンクの、読み上げの名前とテストでの名前。
    @MainActor func articleLink(_ article: LibraryArticle, in model: AppModel) -> some View {
        let parts = [
            article.article.category?.rawValue, article.article.title,
            model.favorites.contains(article.id) ? "お気に入り" : nil,
            model.readArticles.contains(article.id) ? "既読" : nil,
        ]
        return accessibilityLabel(parts.compactMap { $0 }.joined(separator: "、"))
            .accessibilityIdentifier("article-\(article.id)")
    }
}
