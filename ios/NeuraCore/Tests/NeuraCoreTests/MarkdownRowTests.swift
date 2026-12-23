import NeuraCore
import Testing

@Test func eachBlockIsOneRowInOrder() {
    let rows = MarkdownRow.rows(of: "## 見出し\n\n段落\n\n- 1\n- 2\n\n```\ncode\n```")
    #expect(rows.map(\.block) == [
        .heading(level: 2, text: "見出し"), .paragraph("段落"),
        .list(items: [.init(indent: 0, number: nil, text: "1"), .init(indent: 0, number: nil, text: "2")]),
        .code(language: nil, text: "code"),
    ])
    #expect(rows.map(\.id) == [0, 1, 2, 3])
}

@Test func emptyBodyHasNoRows() {
    #expect(MarkdownRow.rows(of: "").isEmpty)
}

/// 項目が多いリストを1つの部品にすると、見えない項目まで一度に作ることになる。
@Test func longListIsDividedWithoutLosingItems() {
    let rows = MarkdownRow.rows(of: (1...1_005).map { "\($0). 項目\($0)" }.joined(separator: "\n") + "\n\n後")
    let lists = rows.compactMap { row -> [MarkdownListItem]? in
        if case .list(let items) = row.block { items } else { nil }
    }
    #expect(lists.allSatisfy { !$0.isEmpty && $0.count <= 20 })
    #expect(lists.flatMap { $0 }.map(\.number) == (1...1_005).map { $0 })
    #expect(rows.map(\.id) == Array(rows.indices))
    #expect(rows.last?.block == .paragraph("後"))
}

// MARK: - 表の列の幅

@Test func columnWidthFollowsTheLongestCell() {
    // 半角1文字を1、全角1文字を2と数える
    #expect(TableLayout.columnWidths(header: ["項目", "LLM"], rows: [["動かす場所", "cloud only"]]) == [10, 10])
}

@Test func columnWidthHasLimits() {
    let widths = TableLayout.columnWidths(header: ["", "a"], rows: [[String(repeating: "長", count: 100), "b"]])
    #expect(widths == [TableLayout.widthRange.upperBound, TableLayout.widthRange.lowerBound])
}

@Test func columnWidthAcceptsShortRows() {
    #expect(TableLayout.columnWidths(header: ["12345678", "12345678"], rows: [["1234567890"], []]) == [10, 8])
}
