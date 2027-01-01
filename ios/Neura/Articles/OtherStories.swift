import NeuraCore
import SwiftUI

/// 表紙のほかの記事。横に動かして見る。大きな文字では、題名が読めるように縦に並べる。
@MainActor
struct OtherStories: View {
    let articles: [LibraryArticle]
    /// いつも黒い地の画面か。「今日」では、iPhone の設定に合わせた文字の色にする。
    var isOnNight = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if articles.isEmpty {
            EmptyView()
        } else if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(articles) { StoryRow(article: $0, isOnNight: isOnNight) }
            }
            .padding(.horizontal, 20)
        } else {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(articles) { StoryTile(article: $0, isOnNight: isOnNight) }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
    }
}

@MainActor
private struct StoryTile: View {
    let article: LibraryArticle
    let isOnNight: Bool
    @Environment(AppModel.self) private var model
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 172

    var body: some View {
        NavigationLink(value: AppRoute.article(article.id)) {
            VStack(alignment: .leading, spacing: 7) {
                StoryArt(article: article)
                    .frame(height: width * 0.62)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.bottom, 2)
                StoryCaption(article: article, isOnNight: isOnNight)
            }
            .frame(width: width, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .articleLink(article, in: model)
    }
}

/// 小さな絵と題名の1行。検索の結果でも使う。
@MainActor
struct StoryRow: View {
    let article: LibraryArticle
    var isOnNight = true
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationLink(value: AppRoute.article(article.id)) {
            HStack(alignment: .top, spacing: 14) {
                // とても大きな文字では、題名の幅を残す
                if !typeSize.isAccessibilitySize {
                    StoryArt(article: article)
                        .frame(width: 92, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                StoryCaption(article: article, isOnNight: isOnNight).frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .articleLink(article, in: model)
    }
}

/// 分類と題名。既読の題名は薄くする。
@MainActor
private struct StoryCaption: View {
    let article: LibraryArticle
    let isOnNight: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if let category = article.article.category {
                    // 分類の色は、白い地では読めない
                    CategoryLabel(category: category)
                        .font(.caption.bold())
                        .foregroundStyle(isOnNight ? CategoryTone(category).color : Palette.note)
                }
                StoryMarks(articleID: article.id, color: isOnNight ? .white.opacity(0.8) : Palette.note)
            }
            Text(article.article.title)
                .font(.subheadline.bold())
                .lineSpacing(3)
                .foregroundStyle((isOnNight ? .white : Palette.ink).opacity(isRead ? 0.65 : 1))
        }
        .multilineTextAlignment(.leading)
    }

    private var isRead: Bool { model.readArticles.contains(article.id) }
}
