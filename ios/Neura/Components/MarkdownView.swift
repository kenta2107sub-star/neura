import NeuraCore
import SwiftUI

/// Markdown の本文を、その前後の部品と一緒に縦に並べる画面。
///
/// 本文は約21万字になることがある。見えているところだけを作れるように、全体を1つの `LazyVStack` にする。
/// そのため、この画面を別の `ScrollView` や `VStack` の中に入れない。
@MainActor
struct MarkdownView<Header: View, Footer: View>: View {
    private let source: String
    private let emptyMessage: String
    private let header: Header
    private let footer: Footer
    /// 分け終わるまで `nil`。
    @State private var rows: [MarkdownRow]?

    /// 表示する本文がないときは、`emptyMessage` を出す。
    init(
        source: String, emptyMessage: String,
        @ViewBuilder header: () -> Header, @ViewBuilder footer: () -> Footer
    ) {
        self.source = source
        self.emptyMessage = emptyMessage
        self.header = header()
        self.footer = footer()
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                header
                if let rows {
                    ForEach(rows) { MarkdownRowView(row: $0) }
                    if rows.isEmpty { Text(emptyMessage).foregroundStyle(.secondary) }
                    footer
                }
            }
            .padding()
        }
        .environment(\.openURL, OpenURLAction { $0.isWeb ? .systemAction : .discarded })
        .task(id: source) {
            let source = source
            let parsed = await Task.detached(priority: .userInitiated) { MarkdownRow.rows(of: source) }.value
            if !Task.isCancelled { rows = parsed }
        }
    }
}

@MainActor
private struct MarkdownRowView: View {
    let row: MarkdownRow

    var body: some View {
        switch row.block {
        case .heading(let level, let text): HeadingBlock(level: level, text: text)
        case .paragraph(let text): InlineText(source: text)
        case .list(let items): ListBlock(items: items)
        case .quote(let text): QuoteBlock(text: text)
        case .code(let language, let text): CodeBox(text: text, copyText: row.copyText, language: language)
        case .table(let header, let rows): TableBlock(header: header, rows: rows)
        case .divider: Divider()
        }
    }
}

@MainActor
private struct HeadingBlock: View {
    let level: Int
    let text: String

    var body: some View {
        InlineText(source: text)
            .font(font)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private var font: Font {
        switch level {
        case 1: .title3.bold()
        case 2: .headline
        default: .subheadline.bold()
        }
    }
}

@MainActor
private struct ListBlock: View {
    let items: [MarkdownListItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items.indices, id: \.self) { ListItemRow(item: items[$0]) }
        }
    }
}

@MainActor
private struct ListItemRow: View {
    let item: MarkdownListItem

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: item.number.map { "\($0)." } ?? "・")
                .monospacedDigit()
                .accessibilityHidden(item.number == nil)
            InlineText(source: item.text)
        }
        // 入れ子が深くても、文字の幅を残す
        .padding(.leading, CGFloat(min(item.indent, 4)) * 16)
    }
}

@MainActor
private struct QuoteBlock: View {
    let text: String

    var body: some View {
        InlineText(source: text)
            .foregroundStyle(.secondary)
            .padding(.leading, 12)
            .overlay(alignment: .leading) {
                Rectangle().fill(Color.secondary).frame(width: 3)
            }
    }
}
