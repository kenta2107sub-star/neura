/// 本文の画面の1行。見えているものだけを作れるように、大きな部品は分ける。
public struct MarkdownRow: Identifiable, Sendable, Equatable {
    /// 上からの順番。
    public let id: Int
    public let block: MarkdownBlock
    /// コードの全文。分けたコードでは最初の部分だけが持つ。`block` の文字は、表示用に折り返してある。
    public let copyText: String?

    /// 1行に入る文字数の上限。
    public static let textLimit = 6000
    private static let listTextLimit = 3000
    private static let maxItems = 20
    private static let maxTableRows = 30
    /// これより長い欄がある表は、段落にする。
    private static let cellLimit = 500
    /// 表の1行の文字数の上限。見出しの行と合わせても `textLimit` に収まる。
    private static let tableRowLimit = 3000

    public static func rows(of source: String) -> [MarkdownRow] {
        MarkdownParser.parse(source).flatMap(divided).enumerated().map { index, part in
            MarkdownRow(id: index, block: part.block, copyText: part.copyText)
        }
    }

    private typealias Part = (block: MarkdownBlock, copyText: String?)

    private static func divided(_ block: MarkdownBlock) -> [Part] {
        switch block {
        case .heading, .paragraph, .divider:
            // 長さの上限は `MarkdownParser` が守る
            return [(block, nil)]
        case .quote(let text):
            return MarkdownParser.split(text).map { (.quote($0), nil) }
        case .list(let items):
            return dividedList(items).map { ($0, nil) }
        case .table(let header, let rows):
            return dividedTable(header, rows).map { ($0, nil) }
        case .code(let language, let text):
            return CodeLayout.parts(of: text).enumerated().map { index, part in
                (.code(language: language, text: part), index == 0 ? text : nil)
            }
        }
    }

    private static func dividedList(_ items: [MarkdownListItem]) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var group: [MarkdownListItem] = []
        var count = 0
        func flush() {
            if !group.isEmpty { blocks.append(.list(items: group)) }
            group = []
            count = 0
        }
        for item in items {
            // 長い項目の続きは、印を何度も付けないように段落にする
            let parts = MarkdownParser.split(item.text)
            guard let first = parts.first else { continue }
            if group.count == maxItems || count + first.count > listTextLimit { flush() }
            group.append(MarkdownListItem(indent: item.indent, number: item.number, text: first))
            count += first.count
            if parts.count > 1 {
                flush()
                blocks += parts.dropFirst().map(MarkdownBlock.paragraph)
            }
        }
        flush()
        return blocks
    }

    private static func dividedTable(_ header: [String], _ rows: [[String]]) -> [MarkdownBlock] {
        let isTooLarge = ([header] + rows).contains { row in
            let counts = row.map(\.count)
            return counts.contains { $0 > cellLimit } || counts.reduce(0, +) > tableRowLimit
        }
        if isTooLarge {
            return ([header] + rows).flatMap { row -> [MarkdownBlock] in
                let text = row.filter { !$0.isEmpty }.joined(separator: " | ")
                return MarkdownParser.split(text).map(MarkdownBlock.paragraph)
            }
        }
        var blocks: [MarkdownBlock] = []
        var group: [[String]] = []
        var count = 0
        for row in rows {
            let size = row.reduce(0) { $0 + $1.count }
            if group.count == maxTableRows || count + size > tableRowLimit {
                blocks.append(.table(header: header, rows: group))
                group = []
                count = 0
            }
            group.append(row)
            count += size
        }
        blocks.append(.table(header: header, rows: group))
        return blocks
    }
}

/// コードの表示の大きさ。
public enum CodeLayout {
    /// 半角の文字数で表した、1行の幅の上限。これより広いと、描けないことがある。
    private static let maxWidth = 200
    private static let maxLines = 200

    /// 長い行を折り返し、縦に長いコードを分ける。改行で全部をつなぐと、折り返したコードになる。
    /// 見えない文字は、折り返す前に見える形に直す（後で直すと、行が長くなりすぎて描けないことがある）。
    public static func parts(of code: String) -> [String] {
        var parts: [String] = []
        var lines: [Substring] = []
        var count = 0
        for line in HiddenCharacters.revealed(code).split(separator: "\n", omittingEmptySubsequences: false).flatMap(wrapped) {
            // 改行も1文字と数える
            if lines.count == maxLines || count + line.count + 1 > MarkdownRow.textLimit {
                parts.append(lines.joined(separator: "\n"))
                lines = []
                count = 0
            }
            lines.append(line)
            count += line.count + 1
        }
        parts.append(lines.joined(separator: "\n"))
        return parts
    }

    private static func wrapped(_ line: Substring) -> [Substring] {
        if line.utf8.count <= maxWidth { return [line] }
        var parts: [Substring] = []
        var start = line.startIndex
        var width = 0
        for index in line.indices {
            let characterWidth = line[index].unicodeScalars.first.map { $0.value < 0x1100 ? 1 : 2 } ?? 0
            if width + characterWidth > maxWidth {
                parts.append(line[start..<index])
                start = index
                width = 0
            }
            width += characterWidth
        }
        parts.append(line[start...])
        return parts
    }
}

/// 横に動かせる表の、列の幅。
public enum TableLayout {
    /// 半角の文字数で表した、幅の下限と上限。
    public static let widthRange = 6...32

    /// 列ごとに、一番長い欄の幅を半角の文字数で返す。全角は2と数える。
    public static func columnWidths(header: [String], rows: [[String]]) -> [Int] {
        header.indices.map { column in
            let cells = [header[column]] + rows.compactMap { column < $0.count ? $0[column] : nil }
            let widest = cells.map(displayWidth).max() ?? 0
            return min(max(widest, widthRange.lowerBound), widthRange.upperBound)
        }
    }
}

/// 半角を1、全角を2とした幅。
private func displayWidth(_ text: some StringProtocol) -> Int {
    text.unicodeScalars.reduce(0) { $0 + ($1.value < 0x1100 ? 1 : 2) }
}
