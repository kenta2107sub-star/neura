import NeuraCore
import SwiftUI

/// 今日の復習が終わったときの画面。
@MainActor
struct ReviewFinishedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // 文字が大きくて収まらないときだけ、動かせるようにする
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.page)
    }

    private var content: some View {
        VStack(spacing: 8) {
            FinishedCards()
            Text("今日の復習は終わりました")
                .font(.title)
                .bold()
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
            if case .finished(let next?) = model.reviewSummary {
                Text("次の復習：\(next)").foregroundStyle(Palette.note)
            }
            Button("「今日」に戻る") { dismiss() }
                .buttonStyle(PillButtonStyle(.primary))
                .padding(.top, 20)
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
    }
}

/// 重なった3枚のカードの絵。
@MainActor
private struct FinishedCards: View {
    var body: some View {
        ZStack {
            card(.data).rotationEffect(.degrees(-10)).offset(x: -52, y: 4)
            card(.agents).rotationEffect(.degrees(10)).offset(x: 52, y: 4)
            card(.basics).offset(y: -22)
        }
        .frame(width: 300, height: 250)
        .accessibilityHidden(true)
    }

    private func card(_ field: TermField) -> some View {
        TermCardFrame {
            FieldArt(field: field)
                .frame(height: 120)
                .clipShape(RoundedRectangle(cornerRadius: FieldArt.cardRadius))
                .padding(.bottom, 30)
        }
        .frame(width: 196)
    }
}
