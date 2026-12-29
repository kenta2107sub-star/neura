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
    /// 絵の地を塗るか。地を、絵より広い部品の側で塗るときは `false`。
    var hasGround = true

    var body: some View {
        let field = TermField(field: term.field)
        PictureCanvas(
            scene: TermPicture.of(term.id)?.scene, emblem: field.glyph, tone: PictureTone(field), isShadow: isShadow,
            hasGround: hasGround)
    }
}

/// 記事の絵。飾りなので読み上げない。
@MainActor
struct StoryArt: View {
    let article: LibraryArticle
    /// 縦に余ったときの置き場所。0 が上の端、1 が下の端。
    var place: CGFloat = 0.5
    /// `place` で決めた場所から、下へずらす長さ。
    var shift: CGFloat = 0
    /// 枠に収まる大きさに対する、絵の大きさ。文字の場所を残すときに小さくする。
    var zoom: CGFloat = 1
    /// 文字の後ろに敷くか。とても大きな文字では絵と重なるので、地の色だけにする。
    var isBehindText = false
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isHidden = isBehindText && typeSize.isAccessibilitySize
        PictureCanvas(
            scene: isHidden ? nil : model.articlePictures.scene(for: article), emblem: nil,
            tone: PictureTone(article.article.category), place: place, shift: shift, zoom: zoom)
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
    var shift: CGFloat = 0
    var zoom: CGFloat = 1
    /// 地の一番上の色。決めると、地の色を上から下へ変える。上のバーの色とつなげるとき。
    var top: UInt32?
    var hasGround = true
    @Environment(\.pictureStyle) private var style

    var body: some View {
        let (scene, emblem, tone, isShadow, style) = (scene, emblem, tone, isShadow, style)
        let (place, shift, zoom, top, hasGround) = (place, shift, zoom, top, hasGround)
        Canvas { context, size in
            if hasGround { Self.paintGround(context, size, tone: tone, style: style, isShadow: isShadow, top: top) }
            let art = PicturePen.size, scale = min(size.width / art.width, size.height / art.height) * zoom
            context.translateBy(
                x: (size.width - art.width * scale) / 2, y: (size.height - art.height * scale) * place + shift)
            context.scaleBy(x: scale, y: scale)
            let pen = PicturePen(context: context, tone: tone, style: style, isShadow: isShadow)
            if let scene { pen.draw(scene) } else if let emblem { pen.emblem(emblem) }
        }
        .accessibilityHidden(true)
    }

    nonisolated private static func paintGround(
        _ context: GraphicsContext, _ size: CGSize, tone: PictureTone, style: PictureStyle, isShadow: Bool,
        top: UInt32?
    ) {
        let frame = Path(CGRect(origin: .zero, size: size))
        guard !isShadow else {
            let color = style == .night ? blend(0x0C1020, tone.dark, 0.55) : tone.pale
            return context.fill(frame, with: .color(Color(rgb: color)))
        }
        let ground = tone.ground(style)
        context.fill(frame, with: .linearGradient(
            Gradient(colors: [Color(rgb: top ?? ground.start), Color(rgb: ground.end)]),
            startPoint: .zero, endPoint: CGPoint(x: top == nil ? size.width : 0, y: size.height)))
    }
}
