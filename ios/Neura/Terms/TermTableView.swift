import NeuraCore
import SwiftUI

/// 用語の比較や方法の表。横に動かして読む。読み上げでは、1行を1つにまとめる。
@MainActor
struct TermTableView: View {
    let table: TermTable
    /// 半角1文字の幅。文字サイズの設定に合わせる。
    @ScaledMetric(relativeTo: .subheadline) private var unit: CGFloat = 8

    /// 文字を大きくしても、1つの列が画面に収まる幅。
    private static let maxColumnWidth: CGFloat = 280

    var body: some View {
        let widths = TableLayout.columnWidths(header: table.columns, rows: table.rows)
            .map { min(CGFloat($0) * unit, Self.maxColumnWidth) }
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 6, verticalSpacing: 8) {
                TermTableHeader(columns: table.columns, widths: widths)
                ForEach(table.rows.indices, id: \.self) { index in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    TermTableRow(
                        cells: table.rows[index], widths: widths,
                        spokenText: table.spokenText(of: table.rows[index]))
                }
            }
            // 端まで動かしたときに、最後の列を画面の端から離す
            .padding(.trailing, 28)
            .padding(.bottom, 8)
        }
        // 右に続きがあることが分かるように、端をぼかす
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 28)
            }
        }
    }
}

@MainActor
private struct TermTableHeader: View {
    let columns: [String]
    let widths: [CGFloat]

    var body: some View {
        GridRow {
            ForEach(columns.indices, id: \.self) { index in
                Text(columns[index])
                    .font(.subheadline)
                    .bold()
                    .frame(width: widths[index], alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}

@MainActor
private struct TermTableRow: View {
    let cells: [String]
    let widths: [CGFloat]
    let spokenText: String

    var body: some View {
        GridRow {
            ForEach(Array(zip(cells, widths).enumerated()), id: \.offset) { index, cell in
                Text(cell.0)
                    .font(.subheadline)
                    .frame(width: cell.1, alignment: .leading)
                    // 最初の欄に行の全体を読ませ、ほかの欄は読ませない
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spokenText)
                    .accessibilityHidden(index != 0)
            }
        }
    }
}
