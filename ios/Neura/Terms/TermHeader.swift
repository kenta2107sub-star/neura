import NeuraCore
import SwiftUI

/// 用語の画面の一番上のカード。未学習の間は、絵柄の代わりに「？」を出す。
@MainActor
struct TermHeader: View {
    let term: Term
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TermCardFrame {
            Group {
                if status == .unlearned { UnknownArt(field: field) } else { FieldArt(field: field) }
            }
            // 文字が大きいときは、絵柄を低くして用語名を画面に残す
            .aspectRatio(368 / (typeSize.isAccessibilitySize ? 120 : 210), contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: FieldArt.cardRadius))
            VStack(alignment: .leading, spacing: 8) {
                TermNameText(name: term.name, isProminent: true)
                    .foregroundStyle(FieldPalette(field).title)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("term-title")
                if let fullName = term.fullName, !fullName.isEmpty {
                    Text(fullName).foregroundStyle(Palette.ink).textSelection(.enabled)
                }
                fieldAndStatus
            }
            .padding(EdgeInsets(top: 16, leading: 12, bottom: 10, trailing: 12))
        }
    }

    private var field: TermField { TermField(field: term.field) }
    private var status: TermStatus { model.status(of: term.id) }

    private var fieldAndStatus: some View {
        // 文字が大きいときは縦に並べる
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                fieldName
                Spacer(minLength: 0)
                statusName
            }
            .lineLimit(1)
            VStack(alignment: .leading, spacing: 4) {
                fieldName
                statusName
            }
        }
        .font(.footnote)
    }

    private var fieldName: some View {
        Text(term.field).foregroundStyle(Palette.note)
    }

    private var statusName: some View {
        Text(status.title).bold().foregroundStyle(Palette.ink)
    }
}
