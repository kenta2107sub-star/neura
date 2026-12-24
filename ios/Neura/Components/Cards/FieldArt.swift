import NeuraCore
import SwiftUI

/// 分野の絵柄。与えられた枠いっぱいに広げ、はみ出た分は切り抜く。大きさは使う側で決める。
@MainActor
struct FieldArt: View {
    /// 全体が見える、幅と高さの比。
    static let ratio: CGFloat = 368 / 250
    /// `TermCardFrame` の中に置くときの角丸。
    static let cardRadius: CGFloat = 18

    let field: TermField

    var body: some View {
        let palette = FieldPalette(field)
        let layers = FieldArtShapes.layers(for: field)
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.fill))
            let art = FieldArtShapes.size
            let scale = max(size.width / art.width, size.height / art.height)
            context.translateBy(
                x: (size.width - art.width * scale) / 2, y: (size.height - art.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            for layer in layers {
                let shading = GraphicsContext.Shading.color(layer.paint.color(in: palette))
                if let stroke = layer.stroke {
                    context.stroke(layer.path, with: shading, style: stroke)
                } else {
                    context.fill(layer.path, with: shading)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private extension ArtLayer.Paint {
    func color(in palette: FieldPalette) -> Color {
        switch self {
        case .fill: palette.fill
        case .light: palette.light
        case .deep: palette.deep
        case .white: .white
        }
    }
}

/// まだ覚えていない用語の「？」。大きさは `FieldArt` と同じように決める。
@MainActor
struct UnknownArt: View {
    let field: TermField

    var body: some View {
        let palette = FieldPalette(field)
        GeometryReader { geometry in
            Text(verbatim: "？")
                // 文字ではなく絵なので、文字サイズの設定ではなく枠の高さに合わせる
                .font(.system(size: geometry.size.height * 0.39, weight: .bold))
                .foregroundStyle(palette.title)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.tint)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// 用語の絵柄。未学習の間は「？」にする。大きさは `FieldArt` と同じように決める。
@MainActor
struct TermArt: View {
    let field: TermField
    let status: TermStatus

    var body: some View {
        if status == .unlearned { UnknownArt(field: field) } else { FieldArt(field: field) }
    }
}
