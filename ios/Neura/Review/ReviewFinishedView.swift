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
                Label("次の復習：\(next)", systemImage: "calendar").foregroundStyle(Palette.note)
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

/// 今日復習したカードを、扇形に広げる。最大5枚で、残りは数で示す。
@MainActor
private struct FinishedCards: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false

    private static let limit = 5

    var body: some View {
        let terms = model.reviewedToday, shown = Array(terms.prefix(Self.limit))
        ZStack {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, term in
                let place = CGFloat(index) - CGFloat(shown.count - 1) / 2
                card(term)
                    .rotationEffect(.degrees(isOpen ? Double(place) * 13 : 0), anchor: UnitPoint(x: 0.5, y: 1.7))
            }
        }
        .frame(width: 320, height: 230)
        .overlay(alignment: .bottom) {
            if terms.count > shown.count {
                Text(verbatim: "+\(terms.count - shown.count)")
                    .font(.headline.weight(.black))
                    .foregroundStyle(Palette.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Palette.primary, in: Capsule())
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.25)) { isOpen = true }
        }
    }

    private func card(_ term: Term) -> some View {
        VStack(spacing: 6) {
            TermArt(term: term)
                .aspectRatio(TermArt.ratio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(term.name)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .padding(.horizontal, 4)
        }
        .padding(7)
        .frame(width: 142)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.24), radius: 8, y: 5)
        }
    }
}
