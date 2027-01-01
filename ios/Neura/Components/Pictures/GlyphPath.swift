import NeuraCore
import SwiftUI

/// 部品の絵の1つの図形。24×24 の枠の座標。
struct GlyphPart {
    let path: Path
    let isClosed: Bool
    /// 塗る面があるか。直線だけの開いた形は、角や棒なので塗らない。
    let hasFace: Bool
}

/// `Glyph.shapes` を図形にする。最初に使うときに全部を読み、使い回す。
enum GlyphPath {
    static func parts(of glyph: Glyph) -> [GlyphPart] { all[glyph.name] ?? [] }

    private static let all = Dictionary(uniqueKeysWithValues: Glyph.all.map { ($0.name, $0.shapes.map(part)) })

    /// 「M x y」「L x y」「C x1 y1 x2 y2 x y」「Z」が空白で区切られて並ぶ。
    private static func part(from text: String) -> GlyphPart {
        var words = text.split(separator: " ")[...]
        func number() -> CGFloat { words.popFirst().flatMap { Double($0) }.map { CGFloat($0) } ?? 0 }
        func point() -> CGPoint {
            let x = number(), y = number()
            return CGPoint(x: x, y: y)
        }
        var path = Path(), isClosed = false, isCurved = false
        while let command = words.popFirst() {
            switch command {
            case "M": path.move(to: point())
            case "L": path.addLine(to: point())
            case "C":
                isCurved = true
                let first = point(), second = point()
                path.addCurve(to: point(), control1: first, control2: second)
            case "Z":
                path.closeSubpath()
                isClosed = true
            default: break
            }
        }
        return GlyphPart(path: path, isClosed: isClosed, hasFace: isClosed || isCurved)
    }
}

/// 部品の絵を1つだけ出す。2色で、閉じた形を塗ってから線を重ねる。
@MainActor
struct GlyphIcon: View {
    let glyph: Glyph
    let line: Color
    var fill: Color = .clear
    /// 24 の枠に対する線の太さ。
    var weight: CGFloat = 2

    var body: some View {
        let (parts, line, fill, weight) = (GlyphPath.parts(of: glyph), line, fill, weight)
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.translateBy(x: (size.width - 24 * scale) / 2, y: (size.height - 24 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            for part in parts where part.isClosed { context.fill(part.path, with: .color(fill)) }
            for part in parts {
                context.stroke(part.path, with: .color(line), style: StrokeStyle(
                    lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
