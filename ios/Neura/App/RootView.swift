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
            TodayView().tabItem { Label("今日", systemImage: "sun.max") }.tag(AppTab.today)
            ArticleListView().tabItem { Label("記事", systemImage: "newspaper") }.tag(AppTab.articles)
            TermListView().tabItem { Label("用語", systemImage: "character.book.closed") }.tag(AppTab.terms)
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
