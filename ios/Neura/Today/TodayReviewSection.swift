import NeuraCore
import SwiftUI

/// 今日の復習の残り。終わった日は、次に出るカードの影と日付。
@MainActor
struct TodayReviewSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.reviewSummary {
        case .due(let count):
            NavigationLink(value: TodayRoute.review) {
                TodayReviewRow(terms: model.reviewQueue, title: "復習", detail: "\(count)語", hasStart: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(count)語を復習")
            .accessibilityIdentifier("start-review")
        case .finished(let next):
            TodayReviewRow(
                terms: model.upcomingReviewTerms, isShadow: true, title: next == nil ? "復習" : "次の復習",
                detail: next ?? "終わりました")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    "今日の復習は終わりました" + (next.map { "。次の復習：\($0)" } ?? ""))
                .accessibilityIdentifier("review-finished")
        case .nothingAdded:
            Label("復習する用語はまだありません", systemImage: "rectangle.stack")
                .foregroundStyle(Palette.note)
                .reviewBox()
        }
    }
}

@MainActor
private struct TodayReviewRow: View {
    let terms: [Term]
    var isShadow = false
    let title: String
    let detail: String
    var hasStart = false

    var body: some View {
        // 文字が大きいときは、絵を省く
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                if !terms.isEmpty { CardPile(terms: terms, isShadow: isShadow) }
                texts
                Spacer(minLength: 0)
                if hasStart { start }
            }
            .lineLimit(1)
            HStack(spacing: 14) {
                texts
                Spacer(minLength: 0)
                if hasStart { start }
            }
        }
        .reviewBox()
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.footnote.bold()).foregroundStyle(Palette.note)
            Text(detail).font(.title2.weight(.black)).foregroundStyle(Palette.ink)
        }
    }

    private var start: some View {
        Image(systemName: "play.fill")
            .font(.system(size: 18))
            .foregroundStyle(Palette.onPrimary)
            .frame(width: 46, height: 46)
            .background(Palette.primary, in: Circle())
    }
}

private extension View {
    @MainActor func reviewBox() -> some View {
        padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .background(Palette.box, in: RoundedRectangle(cornerRadius: 20))
    }
}
