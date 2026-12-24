import NeuraCore
import SwiftUI

/// 復習の1枚。表は用語名だけ、裏は一言の説明と表。
@MainActor
struct ReviewCard: View {
    let term: Term
    let isRevealed: Bool
    let reveal: () -> Void
    let answer: (ReviewAnswer) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// VoiceOver の読み上げの位置。
    @AccessibilityFocusState private var focus: Part?

    private enum Part { case name, answer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ReviewProgressText()
                Text(term.name)
                    .font(.largeTitle)
                    .bold()
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("review-term")
                    .accessibilityFocused($focus, equals: .name)
                if isRevealed {
                    Text(term.short)
                        .font(.title3)
                        .accessibilityIdentifier("review-short")
                        .accessibilityFocused($focus, equals: .answer)
                    ReviewDetail(term: term)
                    if typeSize.isAccessibilitySize { buttons }
                } else {
                    // 3つのボタンとは離す。続けて押したときに、そのまま回答しないようにする
                    Button("答えを見る") { reveal() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            // 文字が大きいときは画面をふさぐので、本文の続きに置く
            if isRevealed, !typeSize.isAccessibilitySize {
                buttons.padding().background(.bar)
            }
        }
        .task(id: isRevealed) { await moveFocus() }
    }

    private var buttons: some View {
        ReviewAnswerButtons(termID: term.id, answer: answer)
    }

    private func moveFocus() async {
        // 画面に出た直後の部品には、読み上げの位置を移せないことがある
        try? await Task.sleep(for: .milliseconds(300))
        if !Task.isCancelled { focus = isRevealed ? .answer : .name }
    }
}

@MainActor
private struct ReviewProgressText: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let progress = model.reviewProgress
        Text("\(progress.position) / \(progress.total)")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityLabel("\(progress.total)語のうち\(progress.position)語目")
            .accessibilityIdentifier("review-progress")
    }
}

@MainActor
private struct ReviewDetail: View {
    let term: Term

    var body: some View {
        if let table = term.table { TermTableView(table: table) }
        AINote()
        NavigationLink("解説を読む", value: AppRoute.term(term.id))
            .accessibilityIdentifier("review-term-detail")
    }
}

/// 同じ大きさの3つのボタン。次に出る時期を、それぞれの下に示す。文字がとても大きいときは縦に並べる。
@MainActor
private struct ReviewAnswerButtons: View {
    let termID: String
    let answer: (ReviewAnswer) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { buttons }
        } else {
            HStack(spacing: 8) { buttons }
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
                Text(choice.title).bold()
                Text(interval).font(.caption)
            }
            // 幅の狭い iPhone でも、言葉の途中で改行しない
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityLabel(choice.title)
        .accessibilityHint("次の復習は\(interval)です")
    }
}
