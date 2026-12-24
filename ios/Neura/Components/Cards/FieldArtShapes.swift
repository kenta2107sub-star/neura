import NeuraCore
import SwiftUI

/// 絵柄の1つの図形。`stroke` がないものは塗る。
struct ArtLayer {
    enum Paint { case fill, light, deep, white }

    let path: Path
    let paint: Paint
    var stroke: StrokeStyle?
}

/// 分野ごとの絵柄の図形。後ろにあるものから順に並べる。
enum FieldArtShapes {
    /// 図形の座標の範囲。
    static let size = CGSize(width: 368, height: 250)

    static func layers(for field: TermField) -> [ArtLayer] {
        switch field {
        case .basics: network
        case .data: documents
        case .agents: orbits
        case .design: blocks
        case .materials: hexagons
        case .robotics: robotArm
        }
    }

    /// つながった点。
    private static var network: [ArtLayer] {
        let input = [point(70, 70), point(70, 180)]
        let middle = [point(184, 40), point(184, 125), point(184, 210)]
        let output = point(298, 125)
        let links: [[CGPoint]] = input.flatMap { start in middle.map { [start, $0] } } + middle.map { [$0, output] }
        return links.map { ArtLayer(path: lines($0), paint: .light, stroke: StrokeStyle(lineWidth: 7)) }
            + (input + middle).map { ArtLayer(path: circle($0.x, $0.y, 25), paint: .light) }
            + [ArtLayer(path: circle(output.x, output.y, 44), paint: .white)]
    }

    /// 重なった文書と虫めがね。
    private static var documents: [ArtLayer] {
        [
            ArtLayer(path: box(62, 34, 132, 176, 12).applying(rotation(-9, around: point(130, 130))), paint: .deep),
            ArtLayer(path: box(92, 38, 132, 176, 12), paint: .light),
            ArtLayer(
                path: lines(
                    [point(114, 74), point(202, 74)], [point(114, 102), point(202, 102)],
                    [point(114, 130), point(174, 130)], [point(114, 158), point(164, 158)]),
                paint: .fill, stroke: roundStroke(10)),
            ArtLayer(path: lines([point(272, 180), point(316, 224)]), paint: .white, stroke: roundStroke(24)),
            ArtLayer(path: circle(234, 142, 50), paint: .fill),
            ArtLayer(path: circle(234, 142, 50), paint: .white, stroke: StrokeStyle(lineWidth: 15)),
            ArtLayer(
                path: lines([point(208, 130), point(260, 130)], [point(208, 154), point(242, 154)]),
                paint: .white, stroke: roundStroke(10)),
        ]
    }

    /// 中心の点と、交わる2つの軌道。
    private static var orbits: [ArtLayer] {
        let orbit = Path(ellipseIn: CGRect(x: 184 - 138, y: 125 - 54, width: 138 * 2, height: 54 * 2))
        let center = point(184, 125)
        return [24, -24].map {
            ArtLayer(path: orbit.applying(rotation($0, around: center)), paint: .light, stroke: StrokeStyle(lineWidth: 9))
        } + [
            ArtLayer(path: circle(184, 125, 44), paint: .white),
            ArtLayer(path: circle(58, 70, 22), paint: .deep),
            ArtLayer(path: circle(310, 181, 22), paint: .deep),
            ArtLayer(path: circle(310, 69, 22), paint: .light),
            ArtLayer(path: circle(58, 181, 22), paint: .light),
        ]
    }

    /// 積み上げた3段のブロック。
    private static var blocks: [ArtLayer] {
        [
            ArtLayer(path: box(44, 154, 280, 62, 10), paint: .deep),
            ArtLayer(path: box(84, 94, 200, 60, 10), paint: .light),
            ArtLayer(path: box(134, 34, 100, 60, 10), paint: .white),
        ]
    }

    /// 並んだ六角形。
    private static var hexagons: [ArtLayer] {
        [
            ArtLayer(path: hexagon(120, 88), paint: .light),
            ArtLayer(path: hexagon(222, 88), paint: .white),
            ArtLayer(path: hexagon(171, 176), paint: .deep),
            ArtLayer(path: hexagon(273, 176), paint: .light),
            ArtLayer(path: hexagon(69, 176), paint: .deep),
        ]
    }

    /// ロボットの腕。
    private static var robotArm: [ArtLayer] {
        [
            ArtLayer(
                path: lines([point(96, 206), point(96, 120), point(206, 62), point(280, 128)]),
                paint: .light, stroke: roundStroke(28)),
            ArtLayer(path: box(46, 200, 104, 30, 8), paint: .deep),
            ArtLayer(path: circle(96, 120, 24), paint: .white),
            ArtLayer(path: circle(206, 62, 24), paint: .white),
            ArtLayer(
                path: lines(
                    [point(280, 128), point(280, 162)],
                    [point(254, 200), point(254, 166), point(306, 166), point(306, 200)]),
                paint: .white, stroke: roundStroke(15)),
        ]
    }
}

private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x, y: y)
}

private func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
}

private func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius, style: .circular)
}

/// つながっていない何本かの線を、1つの図形にする。
private func lines(_ groups: [CGPoint]...) -> Path {
    Path { path in
        for points in groups { path.addLines(points) }
    }
}

private func hexagon(_ x: CGFloat, _ y: CGFloat) -> Path {
    Path { path in
        path.addLines([
            point(x, y - 54), point(x + 47, y - 27), point(x + 47, y + 27),
            point(x, y + 54), point(x - 47, y + 27), point(x - 47, y - 27),
        ])
        path.closeSubpath()
    }
}

private func roundStroke(_ width: CGFloat) -> StrokeStyle {
    StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
}

private func rotation(_ degrees: CGFloat, around center: CGPoint) -> CGAffineTransform {
    CGAffineTransform(translationX: center.x, y: center.y)
        .rotated(by: degrees * .pi / 180)
        .translatedBy(x: -center.x, y: -center.y)
}
