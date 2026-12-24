import NeuraCore
import SwiftUI

/// 今日覚える用語。
@MainActor
struct TodayTermSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if let term = model.todayPick?.term {
                TodayTermSummary(term: term)
                NavigationLink("解説を読む", value: AppRoute.term(term.id))
                    .accessibilityIdentifier("today-term-detail")
                if let result = model.todayResultText {
                    Label(result, systemImage: "checkmark.circle")
                } else {
                    TodayTermButtons()
                }
            } else {
                Text("新しい用語はありません").foregroundStyle(.secondary)
            }
        } header: {
            TodayHeader("今日覚える用語")
        }
    }
}

@MainActor
private struct TodayTermSummary: View {
    let term: Term

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                Text(term.name).font(.title2).bold()
                Text(term.field).font(.caption).foregroundStyle(.secondary)
                Text(term.short)
            }
            .accessibilityElement(children: .combine)
            AINote()
        }
    }
}

@MainActor
private struct TodayTermButtons: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // 文字が大きいときは縦に並べる
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { buttons }
            VStack(alignment: .leading, spacing: 12) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        // 一覧の1行に2つのボタンを置くときは、形を決めないと行全体が1つのボタンになる
        Button("覚える") { model.learnToday() }.buttonStyle(.borderedProminent)
        Button("もう知っている") { model.knowToday() }.buttonStyle(.bordered)
    }
}
