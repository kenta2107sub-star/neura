import NeuraCore
import Observation
import SwiftUI

/// 読んでいる場所。変わったときに作り直すのは、これを読む `ReadingProgressBar` だけ。
@MainActor @Observable
final class ReadingPosition {
    /// `ReadingView` の中の座標の名前。
    static let space = "reading"

    /// 一番上に見えている行。本文に入る前は `nil`。
    var row: ReadingRow.ID?
    /// 本文の終わりが見えている。
    var isAtEnd = false
}

/// 部品の背景に置き、一番上に来たときに `position` へ伝える。
///
/// `scrollPosition(id:)` は、行の高さが後から決まる `LazyVStack` では位置が動くことがあり、
/// 番号のない部品（本文の前後）が上にあることも分からないので、使わない。
@MainActor
struct PositionProbe: View {
    let row: ReadingRow.ID?
    let position: ReadingPosition

    var body: some View {
        GeometryReader { geometry in
            let frame = geometry.frame(in: .named(ReadingPosition.space))
            // 帯に隠れない一番上の場所を調べる
            let isAtTop = frame.minY <= ReadingProgressBar.height && frame.maxY > ReadingProgressBar.height
            // 上にある間は動くたびに確かめ、変化を1回逃しても直るようにする
            Color.clear.onChange(of: isAtTop ? frame.minY : nil, initial: true) { _, top in
                if top != nil, position.row != row { position.row = row }
            }
        }
    }
}

/// 読んでいる章と、進み具合の線。章がない本文と、本文に入る前では何も出さない。
@MainActor
struct ReadingProgressBar: View {
    static let height: CGFloat = 44

    let reading: Reading
    let position: ReadingPosition

    var body: some View {
        // `id` は上からの順番
        if let row = position.row, reading.rows.indices.contains(row), let chapter = reading.rows[row].chapter {
            let title = InlineText.plain(reading.chapterTitles[chapter - 1])
            let count = reading.chapterTitles.count
            // 短い本文では、前の章を読んでいるときから終わりが見える
            let isFinished = position.isAtEnd && chapter == count
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text(title).bold().lineLimit(1).foregroundStyle(Palette.ink)
                    Spacer(minLength: 0)
                    Text(verbatim: "\(chapter) / \(count)")
                        .monospacedDigit()
                        .foregroundStyle(Palette.note)
                        .fixedSize()
                }
                .font(.footnote)
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity)
                ProgressLine(progress: isFinished ? 1 : reading.rows[row].progress).frame(height: 4)
            }
            .frame(height: Self.height)
            // 上のバーの後ろまで塗り、動かした本文が透けないようにする
            .background { Palette.card.ignoresSafeArea(edges: .top) }
            // 高さが決まっているので、ナビゲーションバーの題名と同じように、文字の大きさに上限を付ける
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(count)章のうち\(chapter)章目、\(title)")
            .accessibilityIdentifier("reading-progress")
        }
    }
}

@MainActor
private struct ProgressLine: View {
    let progress: Double

    var body: some View {
        Rectangle()
            .fill(Palette.box)
            .overlay {
                Rectangle()
                    .fill(.tint)
                    .scaleEffect(x: progress, y: 1, anchor: .leading)
            }
    }
}
