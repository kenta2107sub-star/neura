import NeuraCore
import SwiftUI

/// 用語の画面の一番上の絵。上のバーと同じ色から始め、つながって見えるようにする。
@MainActor
struct TermPictureHeader: View {
    let term: Term
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pictureStyle) private var style

    /// 上のバーと、引き下げたときに見える所の色。絵の地も、この色から始める。
    ///
    /// 時刻の色は、iOS が後ろの明るさを見て決める。ライトの絵の地は中間の明るさなので、
    /// そのままでは、明るい画面の後に開くと黒くなって読みにくい。濃くすると、いつも白になる（iOS 17.2 で確認）。
    static func top(_ field: TermField, _ style: PictureStyle) -> UInt32 {
        let start = PictureTone(field).ground(style).start
        return style == .book ? blend(start, 0x000000, 0.45) : start
    }

    var body: some View {
        let field = TermField(field: term.field), picture = TermPicture.of(term.id)
        let captions = picture?.captions ?? []
        PictureCanvas(
            scene: picture?.scene, emblem: field.glyph, tone: PictureTone(field),
            place: captions.isEmpty ? 0.4 : 0.15, top: Self.top(field, style))
            // 文字が大きいときは、絵を低くして用語名を画面に残す
            .aspectRatio(368 / (typeSize.isAccessibilitySize ? 150 : captions.isEmpty ? 246 : 240), contentMode: .fit)
            .overlay(alignment: .bottom) {
                if !captions.isEmpty, !typeSize.isAccessibilitySize {
                    HStack(spacing: 0) {
                        ForEach(captions, id: \.self) { caption in
                            Text(caption)
                                .font(.subheadline.weight(.heavy))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 18)
                }
            }
    }
}

/// 用語名、正式名、短い説明、分野と状態。
@MainActor
struct TermTitle: View {
    let term: Term
    @Environment(AppModel.self) private var model

    var body: some View {
        let field = TermField(field: term.field)
        VStack(alignment: .leading, spacing: 8) {
            TermNameText(name: term.name)
                .foregroundStyle(FieldPalette(field).title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("term-title")
            if let fullName = term.fullName, !fullName.isEmpty {
                Text(fullName).font(.footnote.weight(.semibold)).foregroundStyle(Palette.note)
                    .textSelection(.enabled)
            }
            Text(term.brief)
                .font(.title3.bold())
                .foregroundStyle(Palette.ink)
                .textSelection(.enabled)
                .accessibilityIdentifier("term-brief")
            // 文字が大きいときは縦に並べる
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { labels }.lineLimit(1)
                VStack(alignment: .leading, spacing: 4) { labels }
            }
            .font(.footnote)
            .foregroundStyle(Palette.note)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var labels: some View {
        TermStatusLabel(status: model.status(of: term.id))
        Text(term.field)
    }
}
