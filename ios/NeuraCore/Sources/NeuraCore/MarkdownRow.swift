/// 本文の画面の1行。見えているものだけを作れるように、大きなリストは分ける。
public struct MarkdownRow: Identifiable, Sendable, Equatable {
    /// 上からの順番。
    public let id: Int
    public let block: MarkdownBlock

    private static let maxItems = 20

    public static func rows(of source: String) -> [MarkdownRow] {
        MarkdownParser.parse(source).flatMap(divided).enumerated().map { MarkdownRow(id: $0.offset, block: $0.element) }
    }

    private static func divided(_ block: MarkdownBlock) -> [MarkdownBlock] {
        guard case .list(let items) = block, items.count > maxItems else { return [block] }
        return stride(from: 0, to: items.count, by: maxItems).map {
            .list(items: Array(items[$0..<min($0 + maxItems, items.count)]))
        }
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
            let widest = cells.map(width).max() ?? 0
            return min(max(widest, widthRange.lowerBound), widthRange.upperBound)
        }
    }

    private static func width(_ text: String) -> Int {
        text.unicodeScalars.reduce(0) { $0 + ($1.value < 0x1100 ? 1 : 2) }
    }
}
