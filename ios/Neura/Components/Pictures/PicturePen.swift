import NeuraCore
import SwiftUI

/// 絵を描く道具。座標は 368×230 の枠。
struct PicturePen {
    static let size = CGSize(width: 368, height: 230)

    /// 色の役割。`key` は黄色、`body` は主な面、`side` は控えめな面。
    enum Role { case key, body, side }

    let context: GraphicsContext
    let tone: PictureTone
    let style: PictureStyle
    /// 未学習の用語。形だけが分かる2色にする。
    let isShadow: Bool

    // MARK: 色

    /// 輪郭の線。
    var ink: Color {
        if isShadow { return shadowInk }
        return style == .night ? .white : Color(rgb: tone.dark)
    }

    /// つながりや矢印の線。
    var wire: Color {
        if isShadow { return shadowInk }
        return style == .night ? Color(rgb: blend(tone.fill, tone.light, 0.75)) : Color(rgb: tone.light)
    }

    func face(_ role: Role) -> Color {
        if isShadow { return shadow(role == .side ? 0.2 : 0.4) }
        return switch (role, style) {
        case (.key, _): Color(rgb: PictureTone.key)
        case (.body, .book): .white
        case (.body, .night): Color(rgb: tone.fill)
        case (.side, .book): Color(rgb: tone.light)
        case (.side, .night): Color(rgb: tone.dark)
        }
    }

    /// 影の絵の線。小さなカードでも、何の絵か分かる濃さにする。
    private var shadowInk: Color {
        style == .night ? shadow(0.95) : Color(rgb: blend(tone.light, tone.fill, 0.22))
    }

    private func shadow(_ amount: Double) -> Color {
        style == .night
            ? Color(rgb: blend(blend(0x0C1020, tone.dark, 0.55), tone.light, amount * 0.55))
            : Color(rgb: blend(tone.pale, tone.light, amount * 1.3))
    }

    /// 黄色の部品の中の線。ダークの白い線は、黄色の上で見えない。
    private var keyInk: Color {
        style == .night && !isShadow ? Color(rgb: 0x3A2A00) : ink
    }

    // MARK: 部品

    /// 線だけで形が決まる絵。面を塗ると形が崩れる。
    private static let lineArt: Set = ["scissors", "chart-scatter", "chart-line", "text-search", "waves-horizontal"]

    /// 細い線が目立つ絵。黄色にするときは、ライトでも縁を付ける。
    private static let thinArt: Set = ["forklift", "waypoints", "microscope"]

    /// 開いた曲線が、面の縁ではなく棒を表す絵。塗ると別の形に見える。
    private static let curvedBars: Set = ["lock", "microscope"]

    /// 開いた形は始点と終点を直線で結んで塗るので、そこに残る隙間。
    private static let gaps = ["newspaper": CGRect(x: 4, y: 9, width: 2.5, height: 13)]

    func glyph(_ glyph: Glyph, _ x: CGFloat, _ y: CGFloat, _ side: CGFloat, _ role: Role = .body, turn: Double = 0) {
        let c = placed(x, y, side, turn: turn), parts = GlyphPath.parts(of: glyph)
        // 小さな部品でも、大きな部品でも、線の太さが離れすぎないようにする
        let weight = max(1.7, min(2.4, 150 / side))
        let ink = role == .key ? keyInk : ink, face = face(role)
        func stroke(_ color: Color, _ width: CGFloat) {
            for part in parts {
                c.stroke(part.path, with: .color(color), style: StrokeStyle(
                    lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }
        if Self.lineArt.contains(glyph.name) || !parts.contains(where: \.isClosed) {
            // 塗る面がないので、線そのものに色を持たせて縁を付ける
            for part in parts where part.hasFace && !Self.lineArt.contains(glyph.name) { c.fill(part.path, with: .color(face)) }
            stroke(role == .key ? self.ink : ink, weight + 2.2)
            stroke(face, weight + 0.2)
            return
        }
        // 部品の濃い線が地に沈むときは、面の色で縁を付ける。顕微鏡は面が小さいので、黄色でなくても付ける
        let sinks = role == .key
            ? style == .night || Self.thinArt.contains(glyph.name) : style == .book && glyph.name == "microscope"
        if sinks, !isShadow { stroke(face, weight + 2.6) }
        if let gap = Self.gaps[glyph.name] { c.fill(Path(gap), with: .color(face)) }
        for part in parts where part.hasFace && (part.isClosed || !Self.curvedBars.contains(glyph.name)) {
            c.fill(part.path, with: .color(face))
        }
        stroke(ink, weight)
    }

    /// まだないもの、写したもの。
    func ghost(_ glyph: Glyph, _ x: CGFloat, _ y: CGFloat, _ side: CGFloat, _ role: Role = .body) {
        let c = placed(x, y, side), color = role == .key ? face(.key) : wire
        for part in GlyphPath.parts(of: glyph) {
            c.stroke(part.path, with: .color(color), style: StrokeStyle(
                lineWidth: max(1.7, min(2.4, 150 / side)), lineCap: .round, lineJoin: .round, dash: [2, 3]))
        }
    }

    private func placed(_ x: CGFloat, _ y: CGFloat, _ side: CGFloat, turn: Double = 0) -> GraphicsContext {
        var c = context
        c.translateBy(x: x, y: y)
        c.rotate(by: .degrees(turn))
        c.scaleBy(x: side / 24, y: side / 24)
        c.translateBy(x: -12, y: -12)
        return c
    }

    /// 角の丸い板。`dashed` は、まだない場所や、移る前の場所。
    func panel(
        _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ role: Role = .body,
        radius: CGFloat = 10, turn: Double = 0, dashed: Bool = false
    ) {
        var c = context
        c.translateBy(x: x + width / 2, y: y + height / 2)
        c.rotate(by: .degrees(turn))
        let path = Path(
            roundedRect: CGRect(x: -width / 2, y: -height / 2, width: width, height: height), cornerRadius: radius)
        if dashed {
            c.stroke(path, with: .color(wire), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [9, 10]))
        } else {
            c.fill(path, with: .color(face(role)))
            c.stroke(path, with: .color(ink), lineWidth: 5)
        }
    }

    func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ role: Role = .body) {
        let path = circle(x, y, radius)
        context.fill(path, with: .color(face(role)))
        context.stroke(path, with: .color(ink), lineWidth: 4.5)
    }

    func ring(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, color: Color, width: CGFloat) {
        context.stroke(circle(x, y, radius), with: .color(color), lineWidth: width)
    }

    /// 文章の行。`role` は、下にある面の色。
    func text(_ x: CGFloat, _ y: CGFloat, _ widths: [CGFloat], gap: CGFloat = 17, on role: Role = .body) {
        let color: Color = switch (role, style) {
        case _ where isShadow: shadow(0.62)
        case (.key, _): Color(rgb: 0x3A2A00).opacity(0.5)
        case (.body, .book): Color(rgb: tone.light)
        case (.side, .book): Color(rgb: tone.deep).opacity(0.7)
        case (_, .night): Color(rgb: tone.light)
        }
        for (index, width) in widths.enumerated() {
            let line = CGRect(x: x, y: y + CGFloat(index) * gap, width: width, height: 7)
            context.fill(Path(roundedRect: line, cornerRadius: 3.5), with: .color(color))
        }
    }

    /// 絵の中の言葉。
    func word(_ word: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, on role: Role) {
        let color = isShadow ? face(.side) : role != .key && style == .night ? .white : Color(rgb: tone.dark)
        var text = context.resolve(Text(verbatim: word).font(.system(size: size, weight: .black)))
        text.shading = .color(color)
        context.draw(text, at: at(x, y))
    }

    // MARK: 線

    func line(
        _ points: [CGPoint], _ color: Color? = nil, width: CGFloat = 7, dash: [CGFloat] = []
    ) {
        stroke(Path { $0.addLines(points) }, color, width: width, dash: dash)
    }

    func stroke(_ path: Path, _ color: Color? = nil, width: CGFloat = 7, dash: [CGFloat] = []) {
        context.stroke(path, with: .color(color ?? wire), style: StrokeStyle(
            lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }

    /// 矢の先だけ。`turn` が 0 なら右向き。
    func chevron(_ x: CGFloat, _ y: CGFloat, turn: Double = 0, size: CGFloat = 13, color: Color? = nil) {
        var c = context
        c.translateBy(x: x, y: y)
        c.rotate(by: .degrees(turn))
        let head = Path { $0.addLines([at(-size / 2, -size), at(size / 2, 0), at(-size / 2, size)]) }
        c.stroke(head, with: .color(color ?? wire), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
    }

    /// 横向きの矢印。`from` が `to` より右なら左向き。
    func arrow(from: CGFloat, to: CGFloat, y: CGFloat) {
        let isRight = to > from
        line([at(from, y), at(to, y)])
        chevron(to - (isRight ? 5 : -5), y, turn: isRight ? 0 : 180, size: 11)
    }

    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}
