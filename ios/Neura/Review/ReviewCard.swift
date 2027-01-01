import NeuraCore
import SwiftUI

/// 復習の1語。カードと、その下の「めくる」か3つの回答のボタン。
@MainActor
struct ReviewCard: View {
    let term: Term
    let isRevealed: Bool
    let reveal: () -> Void
    let answer: (ReviewAnswer) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// VoiceOver の読み上げの位置。
    @AccessibilityFocusState private var focus: ReviewFocus?

    var body: some View {
        GeometryReader { geometry in
            // 上の線と余白を除いて、カードが画面に収まる高さ
            // 文字が大きいときは、めくると下のボタンがなくなって枠が広がる。カードの高さが変わらないように決めておく
            let height = typeSize.isAccessibilitySize ? 340 : min(max(geometry.size.height - 70, 340), 540)
            ScrollView {
                VStack(spacing: 16) {
                    ReviewProgress()
                    FlipCard(isRevealed: isRevealed) {
                        ReviewCardFront(term: term, minHeight: height, focus: $focus)
                    } back: {
                        ReviewCardBack(term: term, minHeight: height, focus: $focus)
                    }
                    if isRevealed, typeSize.isAccessibilitySize { answerButtons }
                }
                .padding(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isRevealed {
                bottomBar {
                    Button { reveal() } label: {
                        Text("めくる").frame(maxWidth: .infinity, minHeight: 54)
                    }
                    .buttonStyle(PillButtonStyle(.primary))
                }
            } else if !typeSize.isAccessibilitySize {
                // 文字が大きいときは画面をふさぐので、カードの続きに置く
                bottomBar { answerButtons }
            }
        }
        .background(ground)
        .task(id: isRevealed) { await moveFocus() }
    }

    private var ground: Color { FieldPalette(TermField(field: term.field)).ground }

    private var answerButtons: some View {
        ReviewAnswerButtons(termID: term.id, answer: answer)
    }

    private func bottomBar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(EdgeInsets(top: 12, leading: 20, bottom: 14, trailing: 20))
            .background(ground)
    }

    private func moveFocus() async {
        // 画面に出た直後の部品には、読み上げの位置を移せないことがある。答えは、カードが回り終わってから移す
        try? await Task.sleep(for: .milliseconds(isRevealed ? 600 : 300))
        if !Task.isCancelled { focus = isRevealed ? .answer : .name }
    }
}

/// 今日の何語目か。読み上げは、線ではなく数字だけにする。
@MainActor
private struct ReviewProgress: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let progress = model.reviewProgress
        HStack(spacing: 8) {
            // 20語の日でも、1本ずつの線が見えるようにする
            HStack(spacing: progress.total > 8 ? 3 : 8) {
                ForEach(0..<progress.total, id: \.self) { index in
                    Capsule().fill(index < progress.position ? Palette.ink : remaining).frame(height: 8)
                }
            }
            .accessibilityHidden(true)
            Text("\(progress.position) / \(progress.total)")
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize()
                .accessibilityLabel("\(progress.total)語のうち\(progress.position)語目")
                .accessibilityIdentifier("review-progress")
        }
    }

    private var remaining: Color { .white.opacity(colorScheme == .dark ? 0.3 : 1) }
}
