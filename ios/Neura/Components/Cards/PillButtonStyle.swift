import SwiftUI

/// 角の丸い大きなボタン。横いっぱいにするときは、ラベルに `.frame(maxWidth: .infinity)` を付ける。
@MainActor
struct PillButtonStyle: ButtonStyle {
    enum Kind {
        /// 一番すすめる操作。
        case primary
        /// 分野の色の上に置く、もう1つの操作。
        case secondary
        /// 白い画面の上に置く、控えめな操作。
        case plain
    }

    private let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.bold())
            .multilineTextAlignment(.center)
            .foregroundStyle(textColor(for: configuration.role))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 54)
            // 大きな文字で高くなっても、角で文字が欠けないように、カプセルではなく決まった角丸にする
            .background(ground, in: RoundedRectangle(cornerRadius: 27))
            .contentShape(RoundedRectangle(cornerRadius: 27))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }

    private func textColor(for role: ButtonRole?) -> Color {
        // `primary` の地では、取り消せない操作の色が読みにくい
        if kind == .primary { return Palette.onPrimary }
        return role == .destructive ? Palette.destructive : Palette.ink
    }

    private var ground: Color {
        switch kind {
        case .primary: Palette.primary
        case .secondary: Palette.card
        case .plain: Palette.box
        }
    }
}
