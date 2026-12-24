import NeuraCore
import SwiftUI

/// 今日の復習の残り。
@MainActor
struct TodayReviewSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            switch model.reviewSummary {
            case .due(let count):
                NavigationLink(value: TodayRoute.review) {
                    HStack {
                        Text("\(count)語")
                        Spacer()
                        Text("始める")
                    }
                }
                .accessibilityIdentifier("start-review")
            case .finished(let next):
                Text("今日の復習は終わりました")
                if let next { Text("次の復習：\(next)").foregroundStyle(.secondary) }
            case .nothingAdded:
                Text("復習する用語はまだありません").foregroundStyle(.secondary)
            }
        } header: {
            TodayHeader("復習")
        }
    }
}
