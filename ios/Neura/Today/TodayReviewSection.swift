import NeuraCore
import SwiftUI

/// 今日の復習の残り。
@MainActor
struct TodayReviewSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.reviewSummary {
        case .due(let count):
            NavigationLink(value: TodayRoute.review) { TodayReviewLabel(count: count) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start-review")
        case .finished(let next):
            HStack(spacing: 14) {
                Image(systemName: "checkmark").font(.title3.bold()).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("今日の復習は終わりました").bold()
                    if let next {
                        Text("次の復習：\(next)").font(.subheadline).foregroundStyle(Palette.note)
                    }
                }
            }
            .reviewBox()
        case .nothingAdded:
            Text("復習する用語はまだありません").foregroundStyle(Palette.note).reviewBox()
        }
    }
}

private extension View {
    @MainActor func reviewBox() -> some View {
        padding(EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18))
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .background(Palette.box, in: RoundedRectangle(cornerRadius: 20))
    }
}

@MainActor
private struct TodayReviewLabel: View {
    let count: Int

    var body: some View {
        // 文字が大きいときは、絵柄を省いて縦に並べる
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                FieldArt(field: .basics).frame(width: 84, height: 58)
                title
                Spacer(minLength: 0)
                start
            }
            .lineLimit(1)
            VStack(alignment: .leading, spacing: 8) {
                title
                start
            }
            .padding(.leading, 8)
        }
        .foregroundStyle(.white)
        .padding(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .background(FieldPalette(.basics).fill, in: RoundedRectangle(cornerRadius: 20))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    private var title: some View {
        Text("\(count)語を復習").font(.title3).bold()
    }

    private var start: some View {
        HStack(spacing: 10) {
            Text("始める")
            Image(systemName: "chevron.right").accessibilityHidden(true)
        }
        .font(.body.bold())
    }
}
