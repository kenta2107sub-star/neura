import NeuraCore
import SwiftUI

/// 本文の中の用語を押したときに出す、その用語のカード。
@MainActor
struct TermPeekSheet: View {
    let term: Term
    /// このシートを閉じてから、解説を開く。
    let openExplanation: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                TermCardFrame {
                    TermPeekHeader(term: term)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(term.short).font(.body.weight(.semibold)).lineSpacing(4)
                        AINote()
                        Button { openExplanation() } label: { ExplanationLabel(term: term) }
                            .buttonStyle(.plain)
                    }
                    .padding(.top, 14)
                    .padding(.horizontal, 8)
                }
                Button { dismiss() } label: {
                    Text("閉じて続きを読む").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(.primary))
            }
            .padding(20)
            .padding(.top, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        // 大きな文字では、広げて読めるようにする
        .presentationDetents(typeSize.isAccessibilitySize ? [.medium, .large] : [.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(FieldPalette(TermField(field: term.field)).ground)
    }
}

@MainActor
private struct TermPeekHeader: View {
    let term: Term
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            // 横に並べると、名前の幅が足りない
            VStack(alignment: .leading, spacing: 12) {
                picture
                name
            }
        } else {
            HStack(spacing: 14) {
                picture
                name
            }
        }
    }

    private var field: TermField { TermField(field: term.field) }
    private var status: TermStatus { model.status(of: term.id) }

    private var picture: some View {
        Group {
            if status == .unlearned { UnknownArt(field: field) } else { FieldArt(field: field) }
        }
        .frame(width: 120, height: 82)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(term.name)
                .font(.title2.bold())
                .foregroundStyle(FieldPalette(field).title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("term-peek")
            Text("\(term.field)、\(status.title)").font(.footnote).foregroundStyle(Palette.note)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
