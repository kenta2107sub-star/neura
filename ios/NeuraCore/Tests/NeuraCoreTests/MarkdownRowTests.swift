import Foundation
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

// MARK: - 1行の大きさの上限

private func text(of block: MarkdownBlock) -> String {
    switch block {
    case .heading(_, let text), .paragraph(let text), .quote(let text), .code(_, let text): text
    case .list(let items): items.map(\.text).joined()
    case .table(let header, let rows): (header + rows.flatMap { $0 }).joined()
    case .divider: ""
    }
}

/// 空白を除いて比べる（分けるときに、改行や区切りが増えるため）。
private func compact(_ text: some StringProtocol) -> String {
    String(text.filter { !$0.isWhitespace && $0 != "|" })
}

/// 1から順の番号を並べた、`length` 字以上の文字列。一部が消えたり入れ替わったりすると、違う文字列になる。
private func longText(_ length: Int = 200_000, separator: String = "") -> String {
    var text = ""
    var number = 1
    while text.utf8.count < length {
        text += "n\(number)" + separator
        number += 1
    }
    return text
}

@Test(arguments: ["", "- ", "3. ", "> ", "> - ", "## ", "a\n===\n", "~~~\n", "a|b\n-|-\n1|", "a|b\n-|-\n", "x|"], ["", "。", ", ", ". "])
func oneHugeLineIsDividedWithoutLosingText(prefix: String, separator: String) {
    let huge = longText(separator: separator)
    let rows = MarkdownRow.rows(of: prefix + huge)
    #expect(rows.allSatisfy { text(of: $0.block).count <= MarkdownRow.textLimit })
    #expect(compact(rows.map { text(of: $0.block) }.joined()).contains(compact(huge)))
    #expect(rows.map(\.id) == Array(rows.indices))
}

@Test func longListItemKeepsItsNumberOnce() {
    let rows = MarkdownRow.rows(of: "1. 短い\n2. " + longText(10_000, separator: "。") + "\n3. 後")
    let numbers = rows.flatMap { row -> [Int?] in
        if case .list(let items) = row.block { items.map(\.number) } else { [] }
    }
    #expect(numbers == [1, 2, 3])
    #expect(rows.contains { if case .paragraph = $0.block { true } else { false } }, "続きは段落にする")
}

@Test func listIsDividedByItsTotalText() {
    let item = "- " + String(repeating: "あ", count: 1_000)
    let rows = MarkdownRow.rows(of: Array(repeating: item, count: 20).joined(separator: "\n"))
    #expect(rows.count > 1)
    #expect(rows.allSatisfy { text(of: $0.block).count <= MarkdownRow.textLimit })
}

// MARK: - 表

@Test func tableWithAHugeCellBecomesParagraphs() {
    let rows = MarkdownRow.rows(of: "|名前|説明|\n|-|-|\n|a|\(String(repeating: "長", count: 501))|\n|b|短い|")
    #expect(rows.map(\.block) == [
        .paragraph("名前 | 説明"), .paragraph("a | " + String(repeating: "長", count: 501)), .paragraph("b | 短い"),
    ])
}

@Test func longTableRepeatsItsHeader() {
    let source = "|番号|値|\n|-|-|\n" + (1...95).map { "|\($0)|v|" }.joined(separator: "\n")
    let tables = MarkdownRow.rows(of: source).compactMap { row -> [[String]]? in
        if case .table(["番号", "値"], let rows) = row.block { rows } else { nil }
    }
    #expect(tables.map(\.count) == [30, 30, 30, 5])
    #expect(tables.flatMap { $0 }.map(\.[0]) == (1...95).map(String.init))
}

@Test func tableWithoutRowsIsKept() {
    #expect(MarkdownRow.rows(of: "|a|b|\n|-|-|").map(\.block) == [.table(header: ["a", "b"], rows: [])])
}

// MARK: - コード

@Test func dividedCodeIsCopiedAsAWhole() {
    let code = (1...450).map { "line \($0)" }.joined(separator: "\n")
    let rows = MarkdownRow.rows(of: "前\n\n```sh\n\(code)\n```\n\n後")
    let parts = rows.compactMap { row -> String? in
        if case .code("sh", let text) = row.block { text } else { nil }
    }
    #expect(parts.count == 3)
    #expect(parts.joined(separator: "\n") == code)
    // コピーのボタンは、最初の部分だけに付ける
    #expect(rows.map(\.copyText) == [nil, code, nil, nil, nil])
}

@Test func longCodeLineIsWrappedOnlyForDisplay() {
    let line = String(repeating: "x", count: 450)
    let rows = MarkdownRow.rows(of: "```\nshort\n\(line)\n```")
    #expect(rows.map(\.block) == [.code(language: nil, text: """
        short
        \(String(repeating: "x", count: 200))
        \(String(repeating: "x", count: 200))
        \(String(repeating: "x", count: 50))
        """)])
    #expect(rows[0].copyText == "short\n" + line)
}

@Test func codeLineWidthCountsFullWidthAsTwo() {
    let parts = CodeLayout.parts(of: String(repeating: "全", count: 150))
    #expect(parts == [String(repeating: "全", count: 100) + "\n" + String(repeating: "全", count: 50)])
}

@Test func codeKeepsBlankLinesAndIndent() {
    #expect(CodeLayout.parts(of: "a\n\n    b\n") == ["a\n\n    b\n"])
    #expect(CodeLayout.parts(of: "") == [""])
}

/// 実データの本文は、どれも画面の1行に収まる大きさに分かれる。
@Test func everyRealBodyHasSmallRows() throws {
    for body in try realDigests().flatMap(\.articles).compactMap(\.body) {
        #expect(MarkdownRow.rows(of: body).allSatisfy { text(of: $0.block).count <= MarkdownRow.textLimit })
    }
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
