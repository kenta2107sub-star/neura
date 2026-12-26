import NeuraCore
import SwiftUI

/// 小さな用語のカード。`appDestinations()` を付けた画面で使い、押すと用語の画面を開く。
/// 状態は、文字の代わりに影と印で示し、読み上げでは言葉で伝える。
@MainActor
struct MiniTermCard: View {
    let term: Term
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let status = model.status(of: term.id)
        NavigationLink(value: AppRoute.term(term.id)) {
            VStack(spacing: 6) {
                MiniTermPicture(term: term, status: status)
                    // 文字が大きいときはカードの幅も広い。絵まで大きくすると、名前が画面の外に出る
                    .frame(maxHeight: typeSize.isAccessibilitySize ? 120 : nil)
                Text(term.name)
                    .font(.caption.bold())
                    .foregroundStyle(status == .unlearned ? Palette.note : Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(term.name)、\(status.title)")
        .accessibilityIdentifier("term-\(term.id)")
    }
}

/// 集めた用語は色付き、未学習は破線の枠と影。
@MainActor
private struct MiniTermPicture: View {
    let term: Term
    let status: TermStatus

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12), isCollected = status != .unlearned
        TermArt(term: term, isShadow: !isCollected)
            .aspectRatio(TermArt.ratio, contentMode: .fit)
            .clipShape(shape)
            .overlay {
                if !isCollected {
                    shape.strokeBorder(
                        FieldPalette(TermField(field: term.field)).light,
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if let symbol = Self.symbol(for: status) {
                    Image(systemName: symbol)
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(.black)
                        .frame(width: 18, height: 18)
                        .background(.white, in: Circle())
                        .padding(4)
                }
            }
            .shadow(color: Palette.shadow.opacity(isCollected ? 0.2 : 0), radius: 3, y: 2)
    }

    private static func symbol(for status: TermStatus) -> String? {
        switch status {
        case .unlearned: nil
        case .reviewing: "arrow.triangle.2.circlepath"
        case .known: "checkmark"
        }
    }
}

/// 横に動かせる、小さな用語のカードの並び。
@MainActor
struct MiniTermCardRow: View {
    let terms: [Term]
    @ScaledMetric(relativeTo: .caption) private var width: CGFloat = 124

    /// 大きな文字でも、1枚が一番狭い iPhone の画面（320 pt）に収まるようにする。
    private static let maxWidth: CGFloat = 280

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(terms) { MiniTermCard(term: $0).frame(width: min(width, Self.maxWidth)) }
            }
        }
        // 影と、続きのカードを、画面の端まで見せる
        .scrollClipDisabled()
    }
}
