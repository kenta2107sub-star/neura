import NeuraCore
import SwiftUI

/// 本文の前に出す部品。
@MainActor
struct ArticleIntro: View {
    let article: LibraryArticle

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArticleHeader(article: article)
            VStack(alignment: .leading, spacing: 20) {
                if !article.article.keyPoints.isEmpty { ArticleKeyPoints(points: article.article.keyPoints) }
                ArticleSummaryText(summary: article.article.summary)
                if let guide = article.article.oss { OSSGuideView(guide: guide) }
            }
            .padding(EdgeInsets(top: 16, leading: 20, bottom: 12, trailing: 20))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 題名など。ナビゲーションバーから続く紺の地に置く。
@MainActor
private struct ArticleHeader: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 大きな文字で横に並ばないときは、縦に並べる
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    category
                    Spacer(minLength: 0)
                    importance
                }
                VStack(alignment: .leading, spacing: 4) {
                    category
                    importance
                }
            }
            .font(.subheadline.weight(.semibold))
            Text(article.article.title)
                .font(.system(size: titleSize, weight: .bold))
                .lineSpacing(4)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("article-title")
            Text("\(article.article.source)、\(article.deliveredOn.displayText(today: model.todayJST))")
                .font(.footnote)
                .foregroundStyle(Color.white.opacity(0.85))
        }
        .foregroundStyle(.white)
        .textSelection(.enabled)
        .padding(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
        // 引き下げたときに見える場所まで塗る
        .background { Palette.navy.padding(.top, -1000) }
    }

    @ViewBuilder private var category: some View {
        if let category = article.article.category { CategoryLabel(category: category) }
    }

    private var importance: some View {
        Text("重要度 \(article.article.importance)/5")
    }
}

@MainActor
private struct ArticleKeyPoints: View {
    let points: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("要点")
            ForEach(points.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color("AccentColor"))
                        .accessibilityHidden(true)
                    Text(points[index]).lineSpacing(5).textSelection(.enabled)
                }
                .font(.body.weight(.semibold))
                .readingBox()
            }
        }
    }
}

@MainActor
private struct ArticleSummaryText: View {
    let summary: String

    var body: some View {
        let paragraphs = SentenceSplitter.paragraphs(summary)
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("要約")
            ForEach(paragraphs.indices, id: \.self) { index in
                Text(paragraphs[index]).lineSpacing(8).textSelection(.enabled)
            }
            Text("要約と本文はAIが作成").font(.caption).foregroundStyle(Palette.note)
        }
    }
}
