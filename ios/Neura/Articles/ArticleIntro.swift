import NeuraCore
import SwiftUI

/// 本文の前に出す部品。
@MainActor
struct ArticleIntro: View {
    let article: LibraryArticle
    /// 絵を上のバーの後ろまで広げる高さ。
    let topInset: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArticleHeader(article: article, topInset: topInset)
            VStack(alignment: .leading, spacing: 24) {
                if !article.article.keyPoints.isEmpty { ArticleKeyPoints(article: article.article) }
                ArticleSummaryText(
                    summary: article.article.summary, isFolded: !article.article.keyPoints.isEmpty)
                if let guide = article.article.oss { OSSGuideView(guide: guide) }
            }
            .padding(EdgeInsets(top: 4, leading: 20, bottom: 12, trailing: 20))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 絵と題名。題名はここだけに出し、上のバーには出さない。
@MainActor
private struct ArticleHeader: View {
    let article: LibraryArticle
    let topInset: CGFloat
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 大きな文字で横に並ばないときは、縦に並べる
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { details }
                VStack(alignment: .leading, spacing: 8) { details }
            }
            Text(article.article.title)
                .font(.system(size: titleSize, weight: .heavy))
                .lineSpacing(5)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("article-title")
        }
        .foregroundStyle(.white)
        .textSelection(.enabled)
        // 絵の高さを空けて、文字と重ならないようにする。とても大きな文字では絵を出さない
        .padding(EdgeInsets(
            top: typeSize.isAccessibilitySize ? 20 : 150, leading: 20, bottom: 20, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            StoryArt(article: article, place: 0, shift: 50, zoom: 0.8, isBehindText: true)
                .bottomShade()
                .padding(.top, -topInset)
        }
    }

    @ViewBuilder private var details: some View {
        CategoryChip(category: article.article.category)
        Text("\(article.article.source)、\(article.deliveredOn.displayText(today: model.todayJST))")
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.85))
    }
}

/// 要点。数値がある要点は、数値を大きく出し、その下に要点の文をそのまま置く。
@MainActor
private struct ArticleKeyPoints: View {
    let article: Article
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 70

    var body: some View {
        let figure = article.keyFigure
        VStack(alignment: .leading, spacing: 15) {
            if let figure {
                VStack(alignment: .leading, spacing: 4) {
                    Text(figure.number)
                        .font(.system(size: figureSize, weight: .black))
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .foregroundStyle(CategoryTone(article.category).color)
                        // 同じ数値を、下の文で読み上げる
                        .accessibilityHidden(true)
                    Text(article.keyPoints[figure.index])
                        .font(.body.weight(.semibold))
                        .lineSpacing(5)
                        .textSelection(.enabled)
                }
            }
            ForEach(article.keyPoints.indices.filter { $0 != figure?.index }, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(article.keyPoints[index]).font(.body.weight(.medium)).lineSpacing(5).textSelection(.enabled)
                }
            }
        }
        .foregroundStyle(Palette.ink)
    }
}

@MainActor
private struct ArticleSummaryText: View {
    let summary: String
    /// 要点がある記事では、内容が重なるのでたたむ。
    let isFolded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isFolded {
                ReadMore("要約を読む") { text }
            } else {
                SectionTitle("要約")
                text
            }
            Label("要約と本文はAIが作成", systemImage: "sparkles").font(.caption).foregroundStyle(Palette.note)
        }
    }

    private var text: some View {
        let paragraphs = SentenceSplitter.paragraphs(summary)
        return VStack(alignment: .leading, spacing: 12) {
            ForEach(paragraphs.indices, id: \.self) { index in
                Text(paragraphs[index]).lineSpacing(8).textSelection(.enabled)
            }
        }
    }
}
