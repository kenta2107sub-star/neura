import NeuraCore
import SwiftUI

/// 「今日」タブ。
@MainActor
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            TodayContent(ground: ground)
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("今日の学習")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("設定", systemImage: "gearshape") { showsSettings = true }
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

extension View {
    /// 分野の色の画面で、上のバーを同じ色に、下のタブを読みやすい地にする。
    @MainActor func groundBars(_ ground: Color) -> some View {
        toolbarBackground(ground, for: .navigationBar)
            .toolbarBackground(Palette.page, for: .tabBar)
            // 一番下まで動かすとタブの地が消え、分野の色の上に文字が出る
            .toolbarBackground(.visible, for: .tabBar)
    }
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
                    // 題名の後ろと、引き下げたときに見える場所まで塗る
                    .background { ground.padding(.top, -1000) }
                    VStack(spacing: 20) {
                        TodayReviewSection()
                        TodayArticleSection()
                    }
                    .padding(20)
                }
            } else {
                TermCardFrame {
                    NoContentView().frame(maxWidth: .infinity, minHeight: 400)
                }
                .padding(EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20))
            }
        }
        .background(model.hasContent ? Palette.page : ground)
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
