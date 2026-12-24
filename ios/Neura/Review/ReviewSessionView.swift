import NeuraCore
import SwiftUI

/// 今日の復習。1語ずつ出し、答えるたびに保存する。
@MainActor
struct ReviewSessionView: View {
    @Environment(AppModel.self) private var model
    @State private var session = ReviewSession()
    @State private var press = PressGuard()

    var body: some View {
        Group {
            if let term = session.current(in: model) {
                ReviewCard(
                    term: term, isRevealed: session.isRevealed(term.id),
                    reveal: { if press.accepts() { session.reveal(term.id) } },
                    answer: { if press.accepts() { session.answer($0, for: term.id, in: model) } })
                    // 用語ごとに新しく作り、一番上から、表を向けて始める
                    .id(term.id)
                    .groundBars(FieldPalette(TermField(field: term.field)).ground)
            } else {
                ReviewFinishedView()
            }
        }
        .navigationTitle("復習")
        .navigationBarTitleDisplayMode(.inline)
    }
}
