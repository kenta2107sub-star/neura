import NeuraCore
import SwiftUI

/// 今日の記事。まだなければ、最新の配信を日付付きで出す。
@MainActor
struct TodayNewsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let latest = model.todaysArticles
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "newspaper.fill").foregroundStyle(Palette.tab).accessibilityHidden(true)
                    Text("今日のニュース").foregroundStyle(Palette.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if let latest, latest.isToday {
                        Text("\(latest.articles.count)")
                            .foregroundStyle(Palette.note)
                            .accessibilityLabel("\(latest.articles.count)本")
                    }
                }
                .font(.headline.weight(.heavy))
                if latest?.isToday != true {
                    Text("今日の記事はまだありません").foregroundStyle(Palette.note)
                }
                if let latest, !latest.isToday {
                    Text("最新の配信：\(latest.day.displayText(today: model.todayJST))")
                        .foregroundStyle(Palette.ink)
                }
            }
            .padding(.horizontal, 20)
            if let latest { OtherStories(articles: latest.articles, isOnNight: false) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
