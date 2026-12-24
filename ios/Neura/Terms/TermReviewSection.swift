import NeuraCore
import SwiftUI

/// 用語を復習に加える、または外す。
@MainActor
struct TermReviewSection: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            TermStatusLabel(status: model.status(of: termID))
            switch model.status(of: termID) {
            case .unlearned:
                AddToReviewButton(termID: termID)
                Button("もう知っている") { model.markKnown(termID) }
                    .accessibilityIdentifier("mark-known")
            case .reviewing:
                if let day = model.nextReviewText(of: termID) { Text("次の復習：\(day)") }
                RemoveFromReviewButton(termID: termID)
            case .known:
                AddToReviewButton(termID: termID)
            }
        } header: {
            TermSectionHeader("復習")
        }
    }
}

@MainActor
private struct AddToReviewButton: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("復習に加える") { model.addToReview(termID) }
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
        Button("復習から外す", role: .destructive) { isConfirming = true }
            .accessibilityIdentifier("remove-from-review")
            .confirmationDialog("復習から外しますか？", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("外す", role: .destructive) { model.removeFromReview(termID) }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("これまでの復習の進み具合は消えます。")
            }
    }
}
