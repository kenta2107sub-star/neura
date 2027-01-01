import SwiftUI

/// 裏返るカード。`isRevealed` になると表から裏へ回る。最初から `isRevealed` なら、回さずに裏を出す。
/// 表に戻る動きはない。次のカードは `.id` で新しく作る。
@MainActor
struct FlipCard<Front: View, Back: View>: View {
    private let isRevealed: Bool
    private let front: Front
    private let back: () -> Back
    @State private var isFlipped: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var duration: TimeInterval { 0.5 }

    init(isRevealed: Bool, @ViewBuilder front: () -> Front, @ViewBuilder back: @escaping () -> Back) {
        self.isRevealed = isRevealed
        self.front = front()
        self.back = back
        _isFlipped = State(initialValue: isRevealed)
    }

    var body: some View {
        ZStack(alignment: .top) {
            face(front, isShown: !isFlipped, hiddenAngle: 180)
                .allowsHitTesting(!isRevealed)
                .accessibilityHidden(isRevealed)
            // めくる前に作ると、答えが読み上げられたり、次の答えが一瞬見えたりする
            if isRevealed {
                face(back(), isShown: isFlipped, hiddenAngle: -180)
                    // 裏が画面に加わった後に変えないと、裏が回る動きにならない
                    .onAppear { isFlipped = true }
            }
        }
    }

    private func face<Face: View>(_ face: Face, isShown: Bool, hiddenAngle: Double) -> some View {
        face
            .opacity(isShown ? 1 : 0)
            // 前半と後半の速さが同じなので、時間の半分でちょうど90度になる
            .animation(reduceMotion ? nil : .linear(duration: 0.01).delay(Self.duration / 2), value: isShown)
            .rotation3DEffect(
                .degrees(isShown ? 0 : hiddenAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
            .animation(reduceMotion ? nil : .easeInOut(duration: Self.duration), value: isShown)
    }
}
