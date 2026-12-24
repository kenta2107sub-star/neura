import SwiftUI

/// 用語のカードの面。中身は上から左寄せに並ぶ。中の絵柄の角丸は `FieldArt.cardRadius`。
@MainActor
struct TermCardFrame<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background {
                // 影は面だけに付ける。全体に付けると、文字にも影が出る
                RoundedRectangle(cornerRadius: 26)
                    .fill(Palette.card)
                    .shadow(color: Palette.shadow.opacity(0.24), radius: 15, y: 14)
            }
    }
}
