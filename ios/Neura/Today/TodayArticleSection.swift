import NeuraCore
import SwiftUI

/// 今日の記事。まだなければ、最新の配信を日付付きで出す。
@MainActor
struct TodayArticleSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let latest = model.todaysArticles {
            let date = latest.day.displayText(today: model.todayJST)
            Section {
                if !latest.isToday {
                    NoArticlesTodayText()
                    Text("最新の配信：\(date)")
                }
                ForEach(latest.articles) { ArticleRow(article: $0) }
            } header: {
                TodayHeader("今日の記事", detail: latest.isToday ? date : nil)
            }
        } else {
            Section { NoArticlesTodayText() } header: { TodayHeader("今日の記事") }
        }
    }
}

@MainActor
private struct NoArticlesTodayText: View {
    var body: some View {
        Text("今日の記事はまだありません").foregroundStyle(.secondary)
    }
}
