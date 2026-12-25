import NeuraCore
import SwiftUI

/// 同じ大きさの3つのボタン。次に出る時期を、それぞれの下に示す。文字がとても大きいときは縦に並べる。
@MainActor
struct ReviewAnswerButtons: View {
    let termID: String
    let answer: (ReviewAnswer) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { buttons }
        } else {
            HStack(spacing: 10) { buttons }
        }
    }

    private var buttons: some View {
        ForEach(ReviewAnswer.choices, id: \.self) { choice in
            ReviewAnswerButton(termID: termID, choice: choice) { answer(choice) }
        }
    }
}

@MainActor
private struct ReviewAnswerButton: View {
    let termID: String
    let choice: ReviewAnswer
    let action: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let interval = model.nextIntervalText(after: choice, for: termID) ?? ""
        Button { action() } label: {
            VStack(spacing: 2) {
                choice.symbol.font(.body.bold())
                Text(choice.title).bold()
                Text(interval).font(.caption)
            }
            // 幅の狭い iPhone でも、言葉の途中で改行しない
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(6)
            .frame(maxWidth: .infinity, minHeight: 74)
            .foregroundStyle(choice.textColor)
            .background(choice.ground, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.title)
        .accessibilityHint("次の復習は\(interval)です")
    }
}

private extension ReviewAnswer {
    /// `≈` は SF Symbols にないので、文字で出す。
    var symbol: Text {
        switch self {
        case .forgot: Text(Image(systemName: "arrow.counterclockwise"))
        case .unsure: Text(verbatim: "≈")
        case .remembered: Text(Image(systemName: "checkmark"))
        }
    }

    var textColor: Color {
        switch self {
        case .forgot: Palette.forgotText
        case .unsure: Palette.unsureText
        case .remembered: .white
        }
    }

    var ground: Color {
        self == .remembered ? Palette.remembered : Palette.card
    }
}
