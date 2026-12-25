import NeuraCore
import SwiftUI

/// 「今日」タブ。
@MainActor
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()
    @State private var showsSettings = false

    var body: some View {
        NavigationStack(path: $screens.path) {
            TodayContent(ground: ground)
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("今日の学習")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("設定", systemImage: "slider.horizontal.3") { showsSettings = true }
                    }
                }
                .groundBars(ground)
                .appDestinations()
                .navigationDestination(for: TodayRoute.self) { route in
                    switch route {
                    case .review: ReviewSessionView().contentTint()
                    }
                }
        }
        // 分野の色の上では、戻るボタンと設定の青い文字が読みにくい
        .tint(Palette.ink)
        .environment(screens)
        .sheet(isPresented: $showsSettings) { SettingsView() }
    }

    private var ground: Color {
        FieldPalette(model.todayPick.map { TermField(field: $0.term.field) } ?? .basics).ground
    }
}

/// 「今日」タブだけから開く画面。
enum TodayRoute: Hashable {
    case review
}

@MainActor
private struct TodayContent: View {
    let ground: Color
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            if model.hasContent {
                VStack(spacing: 0) {
                    VStack(spacing: 18) {
                        TodayUpdateFailure()
                        TodayTermSection()
                    }
                    .padding(EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20))
                    .frame(maxWidth: .infinity)
                    .background { ground }
                    VStack(spacing: 20) {
                        TodayReviewSection()
                        TodayArticleSection()
                    }
                    .padding(20)
                    // 内容が少なくても、画面の真ん中より下まで届かせて、`groundBackdrop` の境目を隠す
                    .frame(maxWidth: .infinity, minHeight: 320, alignment: .top)
                    .background { Palette.page }
                }
            } else {
                TermCardFrame {
                    NoContentView().frame(maxWidth: .infinity, minHeight: 400)
                }
                .padding(EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20))
            }
        }
        .groundBackdrop(ground, below: model.hasContent ? Palette.page : ground)
    }
}

@MainActor
private struct TodayUpdateFailure: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.updateFailureText != nil {
            UpdateFailureNotice()
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
