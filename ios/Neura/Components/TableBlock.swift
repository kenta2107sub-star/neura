import NeuraCore
import SwiftUI

/// 横に動かせる表。
@MainActor
struct TableBlock: View {
    let header: [String]
    let rows: [[String]]
    /// 半角1文字の幅。文字サイズの設定に合わせる。
    @ScaledMetric(relativeTo: .subheadline) private var unit: CGFloat = 8

    /// 大きな文字でも、1つの列が一番狭い iPhone の画面（320 pt）に収まるようにする。
    private static let maxColumnWidth: CGFloat = 280

    var body: some View {
        let widths = TableLayout.columnWidths(header: header, rows: rows)
            .map { min(CGFloat($0) * unit, Self.maxColumnWidth) }
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 6, verticalSpacing: 8) {
                TableRowCells(cells: header, widths: widths, font: .subheadline.bold())
                ForEach(rows.indices, id: \.self) { index in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    TableRowCells(cells: rows[index], widths: widths, font: .subheadline)
                }
            }
            .padding(.bottom, 8)
        }
        // 右に続きがあることが分かるように、画面の端まで見せる
        .scrollClipDisabled()
    }
}

@MainActor
private struct TableRowCells: View {
    let cells: [String]
    let widths: [CGFloat]
    let font: Font

    var body: some View {
        GridRow {
            ForEach(Array(zip(cells, widths).enumerated()), id: \.offset) { _, cell in
                InlineText(source: cell.0)
                    .font(font)
                    .frame(width: cell.1, alignment: .leading)
            }
        }
    }
}
