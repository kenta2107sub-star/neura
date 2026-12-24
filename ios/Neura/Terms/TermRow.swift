import NeuraCore
import SwiftUI

/// 用語1件の行。`appDestinations()` を付けた画面の `List` の中で使う。
@MainActor
struct TermRow: View {
    let term: Term
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationLink(value: AppRoute.term(term.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(term.name).font(.headline)
                Text(term.short)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                TermStatusLabel(status: model.status(of: term.id))
            }
            .padding(.vertical, 4)
        }
        .accessibilityIdentifier("term-\(term.id)")
    }
}

/// 学習の状態。色を使わず、印と文字で示す。
@MainActor
struct TermStatusLabel: View {
    let status: TermStatus

    var body: some View {
        Label(status.title, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var symbol: String {
        switch status {
        case .unlearned: "circle"
        case .reviewing: "arrow.triangle.2.circlepath"
        case .known: "checkmark.circle"
        }
    }
}
