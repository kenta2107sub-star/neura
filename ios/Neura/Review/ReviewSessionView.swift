import NeuraCore
import SwiftUI

/// 今日の復習。1語ずつ出し、答えるたびに保存する。
@MainActor
struct ReviewSessionView: View {
    @Environment(AppModel.self) private var model
    @State private var session = ReviewSession()

    var body: some View {
        Group {
            if let term = session.current(in: model) {
                ReviewCard(
                    term: term, isRevealed: session.isRevealed(term.id),
                    reveal: { session.reveal(term.id) },
                    answer: { session.answer($0, for: term.id, in: model) })
                    // 用語ごとに、一番上から始める
                    .id(term.id)
            } else {
                ReviewFinishedView()
            }
        }
        .navigationTitle("復習")
        .navigationBarTitleDisplayMode(.inline)
    }
}

@MainActor
private struct ReviewFinishedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView {
            Label("今日の復習は終わりました", systemImage: "checkmark.circle")
        } description: {
            if case .finished(let next?) = model.reviewSummary { Text("次の復習：\(next)") }
        } actions: {
            Button("「今日」に戻る") { dismiss() }.buttonStyle(.borderedProminent)
        }
    }
}
