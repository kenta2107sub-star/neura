import NeuraCore
import SwiftUI

/// 用語を復習に加える、または外す。
@MainActor
struct TermReviewSection: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        TermDetailSection("復習") {
            // 上のカードは画面の外にあるので、押した結果をここにも出す
            TermStatusLabel(status: model.status(of: termID))
            Group {
                switch model.status(of: termID) {
                case .unlearned:
                    // 文字が大きいときは縦に並べる
                    ViewThatFits(in: .horizontal) {
                        // 横に並べるときは、言葉の途中で改行しない
                        HStack(spacing: 10) { unlearnedButtons }.lineLimit(1)
                        VStack(spacing: 10) { unlearnedButtons }
                    }
                case .reviewing:
                    if let day = model.nextReviewText(of: termID) { Text("次の復習：") + Text(day).bold() }
                    RemoveFromReviewButton(termID: termID)
                case .known:
                    AddToReviewButton(termID: termID)
                }
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder private var unlearnedButtons: some View {
        AddToReviewButton(termID: termID)
        Button { model.markKnown(termID) } label: { Text("もう知っている").frame(maxWidth: .infinity) }
            .buttonStyle(PillButtonStyle(.plain))
            .accessibilityIdentifier("mark-known")
    }
}

/// 学習の状態。色を使わず、印と文字で示す。
@MainActor
struct TermStatusLabel: View {
    let status: TermStatus

    var body: some View {
        Label(status.title, systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(Palette.note)
    }

    private var symbol: String {
        switch status {
        case .unlearned: "circle"
        case .reviewing: "arrow.triangle.2.circlepath"
        case .known: "checkmark.circle"
        }
    }
}

@MainActor
private struct AddToReviewButton: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Button { model.addToReview(termID) } label: { Text("復習に加える").frame(maxWidth: .infinity) }
            .buttonStyle(PillButtonStyle(.primary))
            .accessibilityIdentifier("add-to-review")
    }
}

/// 復習の進み具合が消えるので、外す前に確かめる。
@MainActor
private struct RemoveFromReviewButton: View {
    let termID: String
    @Environment(AppModel.self) private var model
    @State private var isConfirming = false

    var body: some View {
        Button(role: .destructive) { isConfirming = true } label: {
            Text("復習から外す").frame(maxWidth: .infinity)
        }
        .buttonStyle(PillButtonStyle(.plain))
        .accessibilityIdentifier("remove-from-review")
        .confirmationDialog("復習から外しますか？", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("外す", role: .destructive) { model.removeFromReview(termID) }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("これまでの復習の進み具合は消えます。")
        }
    }
}
