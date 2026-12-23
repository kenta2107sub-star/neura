import Combine
import NeuraCore
import SwiftUI

/// 3つのタブ。表示中の日付の変化と、画面に戻ったときの更新もここで扱う。
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsError = false

    private let calendarDayChanged = NotificationCenter.default
        .publisher(for: .NSCalendarDayChanged)
        .receive(on: DispatchQueue.main)

    var body: some View {
        TabView {
            TodayView().tabItem { Label("今日", systemImage: "sun.max") }
            ArticleListView().tabItem { Label("記事", systemImage: "newspaper") }
            TermListView().tabItem { Label("用語", systemImage: "character.book.closed") }
        }
        .task {
            await model.load()
            await model.refresh(force: false)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { update() }
        }
        .onReceive(calendarDayChanged) { _ in update() }
        .onChange(of: model.errorMessage) { _, message in showsError = message != nil }
        .alert(model.errorMessage ?? "", isPresented: $showsError) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        }
    }

    private func update() {
        model.dayChanged()
        Task { await model.refresh(force: false) }
    }
}
