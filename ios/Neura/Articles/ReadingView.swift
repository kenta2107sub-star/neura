import NeuraCore
import SwiftUI

/// 記事を続けて読む画面。本文と、その前後の部品を縦に並べる。
///
/// 本文は約21万字になることがある。見えているところだけを作れるように、全体を1つの `LazyVStack` にする。
/// そのため、この画面を別の `ScrollView` や `VStack` の中に入れない。
@MainActor
struct ReadingView<Intro: View, Footer: View>: View {
    /// 分け終わるまで `nil`。
    private let reading: Reading?
    private let marks: ReadingMarks
    private let intro: Intro
    private let footer: Footer
    /// `body` では読まない。読むと、動かすたびに全体を作り直す。
    @State private var position = ReadingPosition()

    init(
        reading: Reading?, marks: ReadingMarks,
        @ViewBuilder intro: () -> Intro, @ViewBuilder footer: () -> Footer
    ) {
        self.reading = reading
        self.marks = marks
        self.intro = intro()
        self.footer = footer()
    }

    var body: some View {
        ScrollView {
            // 行の間は、行の側の余白で空ける。すき間があると、一番上の行を調べられない
            LazyVStack(alignment: .leading, spacing: 0) {
                intro.background { PositionProbe(row: nil, position: position) }
                if let reading {
                    if reading.chapterTitles.isEmpty { BodyTitle(isEmpty: reading.rows.isEmpty) }
                    ForEach(reading.rows) { row in
                        // 種類で中身が変わる行も、いつも1つの部品にする
                        VStack(alignment: .leading, spacing: 0) {
                            ReadingRowView(row: row, marks: marks[row.id])
                        }
                        .background {
                            if row.chapter != nil { PositionProbe(row: row.id, position: position) }
                        }
                    }
                    footer
                        .background { PositionProbe(row: reading.rows.last?.id, position: position) }
                        .onAppear { position.isAtEnd = true }
                        .onDisappear { position.isAtEnd = false }
                }
            }
        }
        .coordinateSpace(.named(ReadingPosition.space))
        // 余白を取らずに重ねる。出し入れしても、本文の位置が動かない
        .overlay(alignment: .top) {
            if let reading { ReadingProgressBar(reading: reading, position: position) }
        }
        .background(Palette.page)
    }
}

/// 章に分けない本文の見出し。
@MainActor
private struct BodyTitle: View {
    let isEmpty: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("本文")
            if isEmpty {
                Text("この記事には本文がありません").readingBox()
            }
        }
        .padding(EdgeInsets(top: 8, leading: 20, bottom: 12, trailing: 20))
    }
}
