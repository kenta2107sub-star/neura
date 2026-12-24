import NeuraCore
import SwiftUI

/// 「今日」タブ。
@MainActor
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            TodayList()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("今日の学習")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("設定", systemImage: "gearshape") { showsSettings = true }
                    }
                }
                .appDestinations()
                .navigationDestination(for: TodayRoute.self) { route in
                    switch route {
                    case .review: ReviewSessionView()
                    }
                }
        }
        .sheet(isPresented: $showsSettings) { SettingsView() }
    }
}

/// 「今日」タブだけから開く画面。
enum TodayRoute: Hashable {
    case review
}

@MainActor
private struct TodayList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.hasContent {
                UpdateFailureNotice()
                TodayTermSection()
                TodayReviewSection()
                TodayArticleSection()
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if !model.hasContent { NoContentView() }
        }
    }
}

/// 「今日」の中の見出し。`Section` の `header` に使う。
@MainActor
struct TodayHeader: View {
    private let title: String
    private let detail: String?

    init(_ title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            // 一覧の見出しの薄い色にしない
            SectionTitle(title).foregroundStyle(Color.primary)
            Spacer()
            if let detail { Text(detail).font(.subheadline) }
        }
    }
}
