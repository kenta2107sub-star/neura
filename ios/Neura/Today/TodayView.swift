import NeuraCore
import SwiftUI

/// 「今日」タブ。
@MainActor
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()
    @State private var showsSettings = false
    /// 「覚える」を押した用語。カードが棚に収まる動きを出している間だけ入る。
    @State private var learned: Term?

    var body: some View {
        NavigationStack(path: $screens.path) {
            TodayContent(ground: ground) { learned = $0 }
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("今日")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Text(model.today.displayText(today: model.today))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .fixedSize()
                    }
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
        .tint(screens.backTint)
        .environment(screens)
        .overlay {
            if let learned {
                LearnedMoment(term: learned) { self.learned = nil }.transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: learned?.id)
        .sheet(isPresented: $showsSettings) { SettingsView().contentTint() }
    }

    private var ground: Color {
        let term = model.todayPick?.term ?? model.showcaseTerm
        return FieldPalette(term.map { TermField(field: $0.field) } ?? .basics).ground
    }
}

/// 「今日」タブだけから開く画面。
enum TodayRoute: Hashable {
    case review
}

@MainActor
private struct TodayContent: View {
    let ground: Color
    let onLearn: (Term) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            if model.hasContent {
                VStack(spacing: 0) {
                    VStack(spacing: 16) {
                        TodayUpdateFailure()
                        TodayTermSection(onLearn: onLearn)
                    }
                    .padding(EdgeInsets(top: 8, leading: 20, bottom: 24, trailing: 20))
                    .frame(maxWidth: .infinity)
                    .background { ground }
                    VStack(spacing: 20) {
                        TodayReviewSection().padding(.horizontal, 20)
                        TodayNewsSection()
                    }
                    .padding(.vertical, 20)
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
