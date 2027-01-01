import NeuraCore
import SwiftUI

/// 復習の画面で、VoiceOver の読み上げの位置を移す先。
enum ReviewFocus {
    case name, answer
}

/// カードの表。分野の印と用語名だけ。用語の絵は答えの手がかりになるので出さない。
@MainActor
struct ReviewCardFront: View {
    let term: Term
    let minHeight: CGFloat
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let field = TermField(field: term.field)
        TermCardFrame {
            VStack(spacing: 0) {
                FieldEmblem(field: field)
                    // 文字が大きいときは、絵を低くして用語名を画面に残す
                    .aspectRatio(typeSize.isAccessibilitySize ? 368 / 120 : TermArt.ratio, contentMode: .fit)
                    .fixedSize(horizontal: false, vertical: true)
                    .clipShape(RoundedRectangle(cornerRadius: TermArt.cardRadius))
                Spacer(minLength: 16)
                TermNameText(name: term.name)
                    .foregroundStyle(FieldPalette(field).title)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("review-term")
                    .accessibilityFocused(focus, equals: .name)
                Spacer(minLength: 16)
                Text("意味を思い出してからめくる")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: minHeight - 20)
        }
    }
}

/// カードの裏。用語の絵、短い説明、表。
@MainActor
struct ReviewCardBack: View {
    let term: Term
    let minHeight: CGFloat
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TermCardFrame {
            VStack(alignment: .leading, spacing: 0) {
                if term.table == nil, !typeSize.isAccessibilitySize {
                    TermArt(term: term)
                        .aspectRatio(TermArt.ratio, contentMode: .fit)
                        .fixedSize(horizontal: false, vertical: true)
                        .clipShape(RoundedRectangle(cornerRadius: TermArt.cardRadius))
                    TermNameText(name: term.name)
                        .foregroundStyle(FieldPalette(TermField(field: term.field)).title)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("review-term")
                        .padding(EdgeInsets(top: 12, leading: 12, bottom: 0, trailing: 12))
                } else {
                    // 表に高さを残す
                    ReviewNameBand(term: term)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(term.brief)
                        .font(.title3)
                        .bold()
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("review-short")
                        .accessibilityFocused(focus, equals: .answer)
                    if let table = term.table {
                        TermTableView(table: table)
                            .fixedSize(horizontal: false, vertical: true)
                            // 右に続きがあることが分かるように、カードの端まで出す
                            .padding(.trailing, -12)
                    }
                    AINote()
                }
                .padding(EdgeInsets(top: 12, leading: 12, bottom: 4, trailing: 12))
                Spacer(minLength: 0)
                ExplanationLink(term: term)
                    .accessibilityIdentifier("review-term-detail")
                    .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity, minHeight: minHeight - 20, alignment: .leading)
        }
    }
}

/// 裏の一番上の、用語名と小さな絵の帯。
@MainActor
private struct ReviewNameBand: View {
    let term: Term
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let field = TermField(field: term.field)
        HStack(spacing: 0) {
            Text(term.name)
                .font(.title2.weight(.black))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("review-term")
                .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
                .frame(maxWidth: .infinity, alignment: .leading)
            // 文字が大きいときは、用語名に幅を使う
            if !typeSize.isAccessibilitySize {
                TermArt(term: term, hasGround: false).frame(width: 154, height: 96)
            }
        }
        .frame(minHeight: 96)
        .background { PictureCanvas(scene: nil, emblem: nil, tone: PictureTone(field)) }
        .clipShape(RoundedRectangle(cornerRadius: TermArt.cardRadius))
    }
}
