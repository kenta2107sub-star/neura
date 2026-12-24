import NeuraCore
import SwiftUI

/// 今日の記事。まだなければ、最新の配信を日付付きで出す。
@MainActor
struct TodayArticleSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let latest = model.todaysArticles {
                let date = latest.day.displayText(today: model.todayJST)
                TodayArticleHeader(date: latest.isToday ? date : nil)
                if !latest.isToday {
                    VStack(alignment: .leading, spacing: 4) {
                        NoArticlesTodayText()
                        Text("最新の配信：\(date)")
                    }
                    .padding(.bottom, 12)
                }
                ForEach(latest.articles) { article in
                    Rectangle().fill(Palette.separator).frame(height: 0.5)
                    ArticleRow(article: article)
                        // 一覧の外では、押せる文字の色と中央寄せになるのを防ぐ
                        .buttonStyle(.plain)
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 10)
                }
            } else {
                TodayArticleHeader(date: nil)
                NoArticlesTodayText()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
private struct TodayArticleHeader: View {
    let date: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            SectionTitle("今日の記事")
            Spacer()
            if let date { Text(date).font(.subheadline).foregroundStyle(Palette.note) }
        }
        .padding(.bottom, 8)
    }
}

@MainActor
private struct NoArticlesTodayText: View {
    var body: some View {
        Text("今日の記事はまだありません").foregroundStyle(Palette.note)
    }
}
