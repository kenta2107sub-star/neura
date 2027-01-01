import Combine
import NeuraCore
import SwiftUI

/// 3つのタブ。表示中の日付の変化と、画面に戻ったときの更新もここで扱う。
@MainActor
struct RootView: View {
    @Bindable var navigation: AppNavigation
    @Environment(AppModel.self) private var model
    @Environment(NoticeSettings.self) private var notice
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    private let calendarDayChanged = NotificationCenter.default
        .publisher(for: .NSCalendarDayChanged)
        .receive(on: DispatchQueue.main)

    var body: some View {
        TabView(selection: $navigation.tab) {
            TodayView().tabItem { TabLabel(title: "今日", symbol: "sun.max") }.tag(AppTab.today)
            ArticleListView().tabItem { TabLabel(title: "記事", symbol: "newspaper") }.tag(AppTab.articles)
            TermListView().tabItem { TabLabel(title: "用語", symbol: "book.closed") }.tag(AppTab.terms)
        }
        .tint(Palette.tab)
        .task { await notice.check() }
        .task {
            await model.load()
            await model.refresh(force: false)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            update()
            // iOS の設定で、通知の許可が変わっていることがある
            Task { await notice.check() }
        }
        .onReceive(calendarDayChanged) { _ in update() }
        .onChange(of: navigation.noticeCount) { Task { await model.refresh(force: true) } }
        .onChange(of: model.upcomingTerms, initial: true) { _, terms in
            if let terms { SharedTerms.save(terms) }
        }
        .saveErrorAlert()
        .environment(\.pictureStyle, PictureStyle(colorScheme))
    }

    private func update() {
        model.dayChanged()
        Task { await model.refresh(force: false) }
    }
}

@MainActor
private struct TabLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        // タブの中の記号は自動で塗りつぶしになるので、線だけの形に戻す
        Label(title, systemImage: symbol).environment(\.symbolVariants, .none)
    }
}
