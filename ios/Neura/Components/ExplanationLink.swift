import NeuraCore
import SwiftUI

/// カードの下に置く「解説を読む」。`appDestinations()` を付けた画面で使う。
@MainActor
struct ExplanationLink: View {
    let term: Term

    var body: some View {
        NavigationLink(value: AppRoute.term(term.id)) { ExplanationLabel(term: term) }
            .buttonStyle(.plain)
    }
}

/// 「解説を読む」の見た目。シートのように、リンクで進めない場所ではボタンに使う。
@MainActor
struct ExplanationLabel: View {
    let term: Term

    var body: some View {
        HStack(spacing: 8) {
            Text("解説を読む")
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").accessibilityHidden(true)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(FieldPalette(TermField(field: term.field)).title)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}
