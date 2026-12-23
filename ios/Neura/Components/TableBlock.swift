import NeuraCore
import SwiftUI

/// 横に動かせる表。
struct TableBlock: View {
    let header: [String]
    let rows: [[String]]
    /// 半角1文字の幅。文字サイズの設定に合わせる。
    @ScaledMetric(relativeTo: .subheadline) private var unit: CGFloat = 8

    var body: some View {
        let widths = TableLayout.columnWidths(header: header, rows: rows).map { CGFloat($0) * unit }
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 8) {
                TableRowCells(cells: header, widths: widths, font: .subheadline.bold())
                ForEach(rows.indices, id: \.self) { index in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    TableRowCells(cells: rows[index], widths: widths, font: .subheadline)
                }
            }
            .padding(.bottom, 8)
        }
    }
}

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
