import SwiftUI

/// 表紙の絵を描く処理。大きさはすべて `unit` を基準にし、枠の形が変わっても同じ見え方にする。
struct CoverPainter {
    private let context: GraphicsContext
    private let size: CGSize
    private let center: CGPoint
    private let tone: CategoryTone
    private var random: CoverRandom
    /// 細長い枠では、短い辺に合わせて小さくする。
    private let unit: CGFloat

    init(context: GraphicsContext, size: CGSize, center: CGPoint, tone: CategoryTone, random: CoverRandom) {
        self.context = context
        self.size = size
        self.center = center
        self.tone = tone
        self.random = random
        unit = min(max(size.width, size.height), min(size.width, size.height) * 1.6)
    }

    mutating func paint(_ shape: CoverShape) {
        paintGround()
        switch shape {
        case .blocks: paintBlocks()
        case .network: paintNetwork()
        case .waves: paintWaves()
        case .bars: paintBars()
        case .orbits: paintOrbits()
        }
    }

    private func paintGround() {
        let frame = Path(CGRect(origin: .zero, size: size))
        context.fill(frame, with: .linearGradient(
            Gradient(colors: [tone.level(0.34), tone.level(0)]),
            startPoint: CGPoint(x: size.width, y: 0), endPoint: CGPoint(x: size.width * 0.1, y: size.height)))
        context.fill(frame, with: .radialGradient(
            Gradient(colors: [tone.color.opacity(0.5), .clear]),
            center: center, startRadius: 0, endRadius: unit * 0.62))
    }

    /// 奥から順に、上と左右の3つの面を塗る。
    private mutating func paintBlocks() {
        let side = unit * 0.085
        for depth in 0..<9 {
            for column in 0..<5 where (0..<5).contains(depth - column) {
                guard random.next() > 0.12 else { continue }
                let x = center.x + CGFloat(2 * column - depth) * side * 0.9
                let y = center.y - side * 1.6 + CGFloat(depth) * side * 0.52
                let height = side * (0.4 + 2.6 * pow(random.next(), 2))
                func corner(_ dx: CGFloat, _ dy: CGFloat, up: CGFloat = 0) -> CGPoint {
                    CGPoint(x: x + dx * side * 0.84, y: y + dy * side * 0.485 - up)
                }
                let front = corner(0, 1), top = corner(0, 1, up: height)
                fill([corner(-1, 0), front, top, corner(-1, 0, up: height)], level: 0.22)
                fill([corner(1, 0), front, top, corner(1, 0, up: height)], level: 0.36)
                let isBright = random.next() > 0.85
                fill([corner(0, -1, up: height), corner(1, 0, up: height), top, corner(-1, 0, up: height)],
                     level: isBright ? 0.95 : 0.46 + 0.14 * random.next())
            }
        }
    }

    private mutating func paintNetwork() {
        var points: [CGPoint] = []
        for _ in 0..<24 {
            let turn = random.next(), distance = unit * 0.5 * random.next().squareRoot()
            let offset = Self.onEllipse(turn: turn, width: distance, height: distance * 0.8)
            points.append(CGPoint(x: center.x + offset.x, y: center.y + offset.y))
        }
        let reach = unit * 0.26
        for (index, start) in points.enumerated() {
            for end in points.dropFirst(index + 1) {
                let distance = hypot(start.x - end.x, start.y - end.y)
                guard distance < reach else { continue }
                var line = Path()
                line.move(to: start)
                line.addLine(to: end)
                context.stroke(
                    line, with: .color(tone.color.opacity(0.75 * (1 - distance / reach))), lineWidth: unit * 0.004)
            }
        }
        for (index, point) in points.enumerated() {
            dot(at: point, radius: unit * (0.008 + 0.024 * random.next()), level: index % 6 == 0 ? 1 : 0.55)
        }
    }

    private mutating func paintWaves() {
        let origin = CGPoint(
            x: center.x + unit * 0.4 * (random.next() - 0.5), y: center.y + unit * 0.24 * (random.next() - 0.5))
        let gap = unit * (0.036 + 0.036 * random.next()), squash = 0.55 + 0.45 * random.next()
        let tilt = Angle.degrees(70 * (random.next() - 0.5)), thickEvery = 2 + Int(random.next() * 3)
        var turned = context
        turned.translateBy(x: origin.x, y: origin.y)
        turned.rotate(by: tilt)
        for index in (0..<13).reversed() {
            let radius = CGFloat(index + 1) * gap
            let ring = CGRect(x: -radius, y: -radius * squash, width: radius * 2, height: radius * 2 * squash)
            turned.stroke(
                Path(ellipseIn: ring), with: .color(tone.level(0.62 - Double(index) * 0.036)),
                lineWidth: gap * (index % thickEvery == 0 ? 0.36 : 0.11))
        }
        dot(at: origin, radius: gap * 0.42, level: 1)
    }

    private mutating func paintBars() {
        let count = 17, gap = unit * 0.062
        for index in 0..<count {
            let offset = index - count / 2
            let swell = exp(-pow(Double(offset) / 4.6, 2))
            let height = unit * (0.05 + 0.62 * swell * (0.35 + 0.65 * random.next()))
            let bar = CGRect(
                x: center.x + CGFloat(offset) * gap - gap * 0.3, y: center.y - height / 2,
                width: gap * 0.6, height: height)
            let level = 0.3 + 0.35 * swell + (random.next() > 0.88 ? 0.3 : 0)
            context.fill(Path(roundedRect: bar, cornerRadius: gap * 0.3), with: .color(tone.level(level)))
        }
    }

    private mutating func paintOrbits() {
        let width = unit * 0.44, height = width * 0.36
        for index in 0..<7 {
            var turned = context
            turned.translateBy(x: center.x, y: center.y)
            turned.rotate(by: .degrees(Double(index) * 25.7 + 40 * random.next()))
            turned.stroke(
                Path(ellipseIn: CGRect(x: -width, y: -height, width: width * 2, height: height * 2)),
                with: .color(tone.level(0.36 + 0.05 * Double(index))), lineWidth: unit * 0.008)
            let place = Self.onEllipse(turn: random.next(), width: width, height: height)
            let radius = unit * (0.014 + 0.014 * random.next())
            let planet = CGRect(x: place.x - radius, y: place.y - radius, width: radius * 2, height: radius * 2)
            turned.fill(Path(ellipseIn: planet), with: .color(tone.level(index % 3 == 0 ? 1 : 0.6)))
        }
        dot(at: center, radius: unit * 0.075, level: 0.9)
    }

    /// 中心から見た、だ円の上の位置。`turn` は1周を1とした角度。
    /// `Double` と `CGFloat` が混ざった式では、iPhone 向けのビルドで `cos` と `sin` を1つに決められない。
    private static func onEllipse(turn: Double, width: CGFloat, height: CGFloat) -> CGPoint {
        let angle: Double = turn * 2 * Double.pi
        let x: Double = cos(angle), y: Double = sin(angle)
        return CGPoint(x: CGFloat(x) * width, y: CGFloat(y) * height)
    }

    private func fill(_ points: [CGPoint], level: Double) {
        var face = Path()
        face.addLines(points)
        face.closeSubpath()
        context.fill(face, with: .color(tone.level(level)))
    }

    private func dot(at point: CGPoint, radius: CGFloat, level: Double) {
        let circle = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: circle), with: .color(tone.level(level)))
    }
}
