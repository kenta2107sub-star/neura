import Combine
import NeuraCore
import SwiftUI

/// 3つのタブ。表示中の日付の変化と、画面に戻ったときの更新もここで扱う。
@MainActor
struct RootView: View {
    @Bindable var navigation: AppNavigation
    @Environment(AppModel.self) private var model
    @Environment(ReminderScheduler.self) private var reminder
    @Environment(\.scenePhase) private var scenePhase

    private let calendarDayChanged = NotificationCenter.default
        .publisher(for: .NSCalendarDayChanged)
        .receive(on: DispatchQueue.main)

    var body: some View {
        TabView(selection: $navigation.tab) {
            TodayView().tabItem { TabLabel(title: "今日", symbol: "sun.max") }.tag(AppTab.today)
            ArticleListView().tabItem { TabLabel(title: "記事", symbol: "newspaper") }.tag(AppTab.articles)
            TermListView().tabItem { TabLabel(title: "用語", symbol: "book.closed") }.tag(AppTab.terms)
        }
        .task { await reminder.check() }
        .task {
            await model.load()
            await model.refresh(force: false)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            update()
            // iOS の設定で、通知の許可が変わっていることがある
            Task { await reminder.check() }
        }
        .onReceive(calendarDayChanged) { _ in update() }
        .saveErrorAlert()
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
