import NeuraCore
import SwiftUI

/// 用語の絵。枠いっぱいに地を塗り、絵は全体が入る大きさにする。大きさは使う側で決める。
@MainActor
struct TermArt: View {
    /// 絵に合う、幅と高さの比。
    static let ratio: CGFloat = PicturePen.size.width / PicturePen.size.height
    /// `TermCardFrame` の中に置くときの角丸。
    static let cardRadius: CGFloat = 18

    let term: Term
    /// 未学習の用語。形だけを見せる。
    var isShadow = false

    var body: some View {
        let field = TermField(field: term.field)
        PictureCanvas(
            scene: TermPicture.of(term.id)?.scene, emblem: field.glyph, tone: PictureTone(field), isShadow: isShadow)
    }
}

/// 記事の絵。飾りなので読み上げない。
@MainActor
struct StoryArt: View {
    let article: LibraryArticle
    /// 縦に余ったときの置き場所。0 が上の端、1 が下の端。
    var place: CGFloat = 0.5
    @Environment(AppModel.self) private var model

    var body: some View {
        PictureCanvas(
            scene: model.articlePictures.scene(for: article), emblem: nil,
            tone: PictureTone(article.article.category), place: place)
    }
}

/// 絵を1枚描く。`scene` がなければ `emblem` を描く。
@MainActor
struct PictureCanvas: View {
    let scene: PictureScene?
    let emblem: Glyph?
    let tone: PictureTone
    var isShadow = false
    var place: CGFloat = 0.5
    /// 地の色を、上から下へ変える。上のバーの色とつなげるとき。
    var isVertical = false
    @Environment(\.pictureStyle) private var style

    var body: some View {
        let (scene, emblem, tone, isShadow, place, style) = (scene, emblem, tone, isShadow, place, style)
        let end = isVertical ? UnitPoint(x: 0, y: 1) : UnitPoint(x: 1, y: 1)
        Canvas { context, size in
            Self.paintGround(context, size, tone: tone, style: style, isShadow: isShadow, end: end)
            let art = PicturePen.size, scale = min(size.width / art.width, size.height / art.height)
            context.translateBy(
                x: (size.width - art.width * scale) / 2, y: (size.height - art.height * scale) * place)
            context.scaleBy(x: scale, y: scale)
            let pen = PicturePen(context: context, tone: tone, style: style, isShadow: isShadow)
            if let scene { pen.draw(scene) } else if let emblem { pen.emblem(emblem) }
        }
        .accessibilityHidden(true)
    }

    nonisolated private static func paintGround(
        _ context: GraphicsContext, _ size: CGSize, tone: PictureTone, style: PictureStyle, isShadow: Bool,
        end: UnitPoint
    ) {
        let frame = Path(CGRect(origin: .zero, size: size))
        guard !isShadow else {
            let color = style == .night ? blend(0x0C1020, tone.dark, 0.55) : tone.pale
            return context.fill(frame, with: .color(Color(rgb: color)))
        }
        let ground = tone.ground(style)
        context.fill(frame, with: .linearGradient(
            Gradient(colors: [Color(rgb: ground.start), Color(rgb: ground.end)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width * end.x, y: size.height * end.y)))
    }
}
