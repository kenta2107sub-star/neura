import NeuraCore
import SwiftUI

/// 今日覚える用語のカードと、「覚える」「知ってる」。
@MainActor
struct TodayTermSection: View {
    /// 「覚える」を押し、保存できた後に呼ぶ。
    let onLearn: (Term) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        if let term = model.todayPick?.term {
            TodayTermCard(term: term)
            if let result = model.todayResultText {
                TodayTermResult(text: result, isReviewed: model.status(of: term.id) == .reviewing)
            } else {
                TodayTermButtons(term: term, onLearn: onLearn)
            }
        } else {
            Text("新しい用語はありません")
                .font(.subheadline.bold())
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            // 代わりに、集めたカードから1枚を出す
            if let term = model.showcaseTerm { TodayTermCard(term: term) }
        }
    }
}

/// 全体を押すと、用語の画面を開く。
@MainActor
private struct TodayTermCard: View {
    let term: Term
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let field = TermField(field: term.field)
        NavigationLink(value: AppRoute.term(term.id)) {
            TermCardFrame {
                TermArt(term: term)
                    // 文字が大きいときは、絵を低くして用語名を画面に残す
                    .aspectRatio(typeSize.isAccessibilitySize ? 368 / 120 : TermArt.ratio, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: TermArt.cardRadius))
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        TermNameText(name: term.name).foregroundStyle(FieldPalette(field).title)
                        Text(term.brief).font(.headline).foregroundStyle(Palette.ink)
                        AINote()
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CardArrow(field: field)
                }
                .padding(EdgeInsets(top: 10, leading: 8, bottom: 6, trailing: 4))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(term.name)、\(term.brief)、AIが出典をもとに作成")
        .accessibilityHint("解説を開きます")
        .accessibilityIdentifier("today-term-detail")
    }
}

@MainActor
private struct TodayTermButtons: View {
    let term: Term
    let onLearn: (Term) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    var body: some View {
        // 文字が大きいときは縦に並べる
        ViewThatFits(in: .horizontal) {
            // 横に並べるときは、言葉の途中で改行しない
            HStack(spacing: 10) { buttons }.lineLimit(1)
            VStack(spacing: 10) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button { learn() } label: { Label("覚える", systemImage: "plus").frame(maxWidth: .infinity) }
            .buttonStyle(PillButtonStyle(.primary))
        Button { model.knowToday() } label: {
            Label("知ってる", systemImage: "checkmark").frame(maxWidth: .infinity)
        }
        .buttonStyle(PillButtonStyle(.secondary))
    }

    /// 動きの前に保存する。途中で閉じても、記録は残る。
    private func learn() {
        model.learnToday()
        // 保存できなかったときは、`saveErrorAlert` が知らせる。読み上げでは、下に出る結果の文で足りる
        guard model.status(of: term.id) == .reviewing, !isVoiceOverOn else { return }
        onLearn(term)
    }
}

/// 押したボタンの場所に出す結果。
@MainActor
private struct TodayTermResult: View {
    let text: String
    let isReviewed: Bool

    var body: some View {
        Label(text, systemImage: isReviewed ? "calendar" : "checkmark")
            .font(.body.bold())
            .foregroundStyle(Palette.ink)
            .padding(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 27))
    }
}
