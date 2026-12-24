import NeuraCore
import SwiftUI

/// 小さな用語のカード。`appDestinations()` を付けた画面で使い、押すと用語の画面を開く。
/// 高さは、同じ行のカードにそろうように広がる。
@MainActor
struct MiniTermCard: View {
    let term: Term
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var minHeight: CGFloat = 158

    var body: some View {
        let status = model.status(of: term.id)
        NavigationLink(value: AppRoute.term(term.id)) {
            VStack(alignment: .leading, spacing: 0) {
                picture(status)
                Text(term.name)
                    .font(.footnote)
                    .bold()
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 6)
                    .padding(.horizontal, 4)
                Spacer(minLength: 4)
                Text(status.title)
                    .font(.caption)
                    .foregroundStyle(Palette.note)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
            }
            .padding(5)
            .frame(minHeight: minHeight, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { MiniCardFace(field: field, isCollected: status != .unlearned) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(term.name)、\(status.title)")
        .accessibilityIdentifier("term-\(term.id)")
    }

    private var field: TermField { TermField(field: term.field) }

    private func picture(_ status: TermStatus) -> some View {
        let palette = FieldPalette(field)
        return Group {
            if status == .unlearned { UnknownArt(field: field) } else { FieldArt(field: field) }
        }
        .aspectRatio(FieldArt.ratio, contentMode: .fit)
        // 文字が大きいときはカードの幅も広い。絵柄まで大きくすると、名前が画面の外に出る
        .frame(height: typeSize.isAccessibilitySize ? 120 : nil)
        .frame(maxWidth: .infinity)
        .background(status == .unlearned ? palette.tint : palette.fill)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// 覚え始めた用語は影のある面、未学習は破線の枠。
@MainActor
private struct MiniCardFace: View {
    let field: TermField
    let isCollected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        if isCollected {
            shape.fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.26), radius: 5, y: 3)
        } else {
            shape.fill(Palette.card)
                .overlay {
                    shape.strokeBorder(
                        FieldPalette(field).light, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
        }
    }
}

/// 横に動かせる、小さな用語のカードの並び。
@MainActor
struct MiniTermCardRow: View {
    let terms: [Term]
    @ScaledMetric(relativeTo: .footnote) private var width: CGFloat = 124

    /// 大きな文字でも、1枚が一番狭い iPhone の画面（320 pt）に収まるようにする。
    private static let maxWidth: CGFloat = 280

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(terms) { MiniTermCard(term: $0).frame(width: min(width, Self.maxWidth)) }
            }
            // 一番高いカードに、ほかのカードの高さをそろえる
            .fixedSize(horizontal: false, vertical: true)
        }
        // 影と、続きのカードを、画面の端まで見せる
        .scrollClipDisabled()
    }
}
