import NeuraCore
import SwiftUI

/// 本文の1行。
@MainActor
struct ReadingRowView: View {
    let row: ReadingRow
    /// 並びは `ReadingMarks` と同じ。
    let marks: [TextMarks]

    var body: some View {
        if case .chapter(let number, let title) = row.content {
            ChapterBand(number: number, title: title)
                .padding(.top, 18)
                .padding(.bottom, 20)
        } else {
            content
                .padding(.bottom, 18)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var content: some View {
        switch row.content {
        case .chapter:
            EmptyView()
        case .subheading(let text):
            InlineText(source: text)
                .font(.body.bold())
                .lineSpacing(6)
                .padding(.top, 14)
                // 次の文との間は、段落の間より狭くする
                .padding(.bottom, -6)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            InlineText(source: text, marks: marks.first ?? TextMarks()).lineSpacing(8)
        case .list(let items):
            ListBlock(items: items, marks: marks)
        case .quote(let text):
            QuoteBlock(text: text, marks: marks.first ?? TextMarks())
        case .code(let language, let text, let copyText):
            CodeBox(text: text, copyText: copyText, language: language)
        case .table(let header, let rows):
            TableBlock(header: header, rows: rows)
        case .divider:
            Divider()
        }
    }
}

/// 章の始まり。画面の端から端まで塗る。
@MainActor
private struct ChapterBand: View {
    let number: Int
    let title: String
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 34

    var body: some View {
        HStack(spacing: 14) {
            Text(verbatim: "\(number)")
                .font(.subheadline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 4)
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Palette.navy, in: Circle())
            Text(InlineText.attributed(title))
                .font(.title3.bold())
                .lineSpacing(4)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(Palette.box)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(number)章、\(InlineText.plain(title))")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("chapter-\(number)")
    }
}

/// 見出しを持つ項目があれば項目ごとに、なければ全体を囲む。
@MainActor
private struct ListBlock: View {
    let items: [ReadingListItem]
    /// 項目ごとに、見出しと説明の2つ。
    let marks: [TextMarks]

    var body: some View {
        if items.contains(where: { $0.title != nil }) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items.indices, id: \.self) { index in
                    row(index, showsBullet: false).readingBox().padding(.leading, indent(index))
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(items.indices, id: \.self) { index in
                    row(index, showsBullet: true).padding(.leading, indent(index))
                }
            }
            .readingBox()
        }
    }

    /// 入れ子が深くても、文字の幅を残す。
    private func indent(_ index: Int) -> CGFloat { CGFloat(min(items[index].indent, 4)) * 16 }

    private func row(_ index: Int, showsBullet: Bool) -> some View {
        ListItemRow(
            item: items[index], showsBullet: showsBullet,
            titleMarks: marks.indices.contains(index * 2) ? marks[index * 2] : TextMarks(),
            textMarks: marks.indices.contains(index * 2 + 1) ? marks[index * 2 + 1] : TextMarks())
    }
}

@MainActor
private struct ListItemRow: View {
    let item: ReadingListItem
    let showsBullet: Bool
    let titleMarks: TextMarks
    let textMarks: TextMarks

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let number = item.number {
                Text(verbatim: "\(number).").bold().monospacedDigit()
            } else if showsBullet {
                Text(verbatim: "•").bold().foregroundStyle(Color("AccentColor")).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                if let title = item.title { InlineText(source: title, marks: titleMarks).font(.body.bold()) }
                if !item.text.isEmpty { InlineText(source: item.text, marks: textMarks) }
            }
            .lineSpacing(6)
        }
        .font(.callout)
    }
}

@MainActor
private struct QuoteBlock: View {
    let text: String
    let marks: TextMarks

    var body: some View {
        InlineText(source: text, marks: marks)
            .font(.callout)
            .lineSpacing(6)
            .padding(.leading, 14)
            .overlay(alignment: .leading) { Rectangle().fill(Palette.note).frame(width: 3) }
            .readingBox()
    }
}

extension View {
    /// 箇条書きなどの囲み。
    @MainActor func readingBox() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.box, in: RoundedRectangle(cornerRadius: 16))
    }
}
