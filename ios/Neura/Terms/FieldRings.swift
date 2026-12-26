import NeuraCore
import SwiftUI

/// 6つの分野の、集めた割合。押すと、その分野へ移る。
@MainActor
struct FieldRings: View {
    let open: (TermField) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 文字が大きいときは、名前が読めるように列を減らす。
    private var columns: [GridItem] {
        let count = typeSize >= .accessibility3 ? 2 : typeSize.isAccessibilitySize ? 3 : 6
        return Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(TermField.allCases, id: \.self) { field in
                let progress = model.fieldProgress(field)
                Button { open(field) } label: {
                    VStack(spacing: 5) {
                        FieldRing(field: field, ratio: CGFloat(progress.collected) / CGFloat(max(progress.total, 1)))
                        VStack(spacing: 1) {
                            Text(field.shortName).bold().foregroundStyle(Palette.ink)
                            Text(verbatim: "\(progress.collected)/\(progress.total)").foregroundStyle(Palette.note)
                        }
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(progress.total == 0)
                .accessibilityLabel("\(field.rawValue)、\(progress.total)枚のうち\(progress.collected)枚")
                .accessibilityHint("この分野へ移ります")
                .accessibilityIdentifier("field-\(field.shortName)")
            }
        }
    }
}

@MainActor
private struct FieldRing: View {
    let field: TermField
    let ratio: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = FieldPalette(field), isDark = colorScheme == .dark
        ZStack {
            Circle().stroke(palette.tint, lineWidth: 5)
            Circle()
                .trim(from: 0, to: ratio)
                .stroke(isDark ? palette.light : palette.fill, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            GlyphIcon(
                glyph: field.glyph, line: isDark ? .white : palette.deep, fill: isDark ? palette.fill : palette.light,
                weight: 1.9)
                .frame(width: 24, height: 24)
        }
        .frame(width: 46, height: 46)
        .padding(3)
    }
}
