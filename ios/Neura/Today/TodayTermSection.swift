import NeuraCore
import SwiftUI

/// 今日覚える用語のカードと、「覚える」「もう知っている」。
@MainActor
struct TodayTermSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let term = model.todayPick?.term {
            TodayTermCard(term: term)
            if let result = model.todayResultText {
                TodayTermResult(text: result)
            } else {
                TodayTermButtons()
            }
        } else {
            Text("新しい用語はありません")
                .bold()
                .foregroundStyle(Palette.ink)
                .padding(18)
                .frame(maxWidth: .infinity)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}

@MainActor
private struct TodayTermCard: View {
    let term: Term
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TermCardFrame {
            FieldArt(field: TermField(field: term.field))
                // 文字が大きいときは、絵柄を低くして用語名を画面に残す
                .aspectRatio(368 / (typeSize.isAccessibilitySize ? 120 : 230), contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: FieldArt.cardRadius))
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    TodayTermName(term: term)
                    Text(term.short).font(.title3).bold().foregroundStyle(Palette.ink)
                }
                .accessibilityElement(children: .combine)
                AINote().padding(.top, 6)
                ExplanationLink(term: term)
                    .accessibilityIdentifier("today-term-detail")
                    .padding(.top, 6)
            }
            .padding(EdgeInsets(top: 10, leading: 12, bottom: 2, trailing: 12))
        }
    }
}

/// 用語名と分野。短い用語名なら、横に並べる。
@MainActor
private struct TodayTermName: View {
    let term: Term

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                TermNameText(name: term.name).frame(maxWidth: .infinity, alignment: .leading)
                field.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                TermNameText(name: term.name)
                field
            }
        }
        .foregroundStyle(FieldPalette(TermField(field: term.field)).title)
    }

    private var field: some View {
        Text(term.field).font(.footnote.weight(.semibold))
    }
}

@MainActor
private struct TodayTermButtons: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // 文字が大きいときは縦に並べる
        ViewThatFits(in: .horizontal) {
            // 横に並べるときは、言葉の途中で改行しない
            HStack(spacing: 10) { buttons }.lineLimit(1).minimumScaleFactor(0.7)
            VStack(spacing: 10) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button { model.learnToday() } label: { Text("覚える").frame(maxWidth: .infinity) }
            .buttonStyle(PillButtonStyle(.primary))
        Button { model.knowToday() } label: { Text("もう知っている").frame(maxWidth: .infinity) }
            .buttonStyle(PillButtonStyle(.secondary))
    }
}

/// 押したボタンの場所に出す結果。
@MainActor
private struct TodayTermResult: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark").accessibilityHidden(true)
            Text(text)
        }
        .font(.body.bold())
        .foregroundStyle(Palette.ink)
        .padding(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 27))
    }
}
