import NeuraCore
import SwiftUI

/// 重ねた用語の絵。最大3枚。飾りなので読み上げない。
@MainActor
struct CardPile: View {
    let terms: [Term]
    var isShadow = false

    var body: some View {
        let shown = Array(terms.prefix(3))
        ZStack {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, term in
                let place = CGFloat(index) - CGFloat(shown.count - 1) / 2
                TermArt(term: term, isShadow: isShadow)
                    .frame(width: 74, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.card, lineWidth: 2.5) }
                    .rotationEffect(.degrees(Double(place) * 9))
                    .offset(x: place * 24, y: abs(place) * 3)
            }
        }
        .frame(width: 128, height: 58)
        .accessibilityHidden(true)
    }
}

/// カードの右に置く、丸い矢印。押すと先へ進むことを示す。
@MainActor
struct CardArrow: View {
    let field: TermField
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        Image(systemName: "chevron.right")
            .font(.system(size: 15, weight: .black))
            .foregroundStyle(isDark ? .black : .white)
            .frame(width: 34, height: 34)
            .background(isDark ? Palette.primary : FieldPalette(field).fill, in: Circle())
            .accessibilityHidden(true)
    }
}
