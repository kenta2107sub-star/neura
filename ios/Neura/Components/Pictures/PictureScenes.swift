import NeuraCore
import SwiftUI

extension PicturePen {
    func draw(_ scene: PictureScene) {
        switch scene {
        case .flow(let glyphs, let key): flow(glyphs, key: key)
        case .trial(let glyphs, let key): flow(glyphs, key: key, isLastPlanned: true)
        case .twoFlows(let top, let bottom, let keys): twoFlows([top, bottom], keys: keys)
        case .stateFlow(let glyphs): stateFlow(glyphs)
        case .cycle(let center, let around): cycle(center, around)
        case .hub(let center, let around): hub(center, around)
        case .gather(let sources, let hero): fan(hero, sources, heroX: 268, sideX: 78)
        case .spread(let hero, let results): fan(hero, results, heroX: 100, sideX: 292)
        case .call(let hero, let tools, let key): call(hero, tools, key: key)
        case .relations(let glyphs): relations(glyphs)
        case .mass(let many, let one): mass(many, one)
        case .versus(let left, let right, let key): versus(left, right, key: key)
        case .pair(let main, let mark): pair(main, mark)
        case .stack(let glyphs, let key): stack(glyphs, key: key)
        case .cards(let glyphs, let key): cards(glyphs, key: key)
        case .twin(let glyph): twin(glyph)
        case .lakehouse(let glyph): lakehouse(glyph)
        case .sealed(let lock, let talk): sealed(lock: lock, talk: talk)
        case .split(let tool): split(tool)
        case .splitWays: splitWays()
        case .rank(let mark): rank(mark)
        case .tokens(let words, let key): tokens(words, key: key)
        case .window: window()
        case .talk(let glyph): talk(glyph)
        case .falseTalk(let glyph): falseTalk(glyph)
        case .network: network()
        case .cluster(let glyph): cluster(glyph)
        case .nearby: nearby()
        case .plan(let glyph): plan(glyph)
        case .nextTrial(let glyph): nextTrial(glyph)
        case .scan(let glyph): scan(glyph)
        case .signal(let glyph): signal(glyph)
        case .repair(let machine, let tool): repair(machine: machine, tool: tool)
        case .rails(let glyph): rails(glyph)
        case .explore(let glyph): explore(glyph)
        }
    }

    /// 絵のない用語に出す、分野の印。
    func emblem(_ glyph: Glyph) {
        dot(184, 115, 78, .side)
        self.glyph(glyph, 184, 115, 104)
    }
}

// MARK: - 進む

private extension PicturePen {
    func flow(_ glyphs: [Glyph], key: Int, isLastPlanned: Bool = false) {
        let xs: [CGFloat] = [62, 184, 306]
        chevron(121, 115)
        chevron(247, 115)
        for (index, glyph) in glyphs.enumerated() {
            let side: CGFloat = index == key ? 108 : 84
            if isLastPlanned, index == glyphs.count - 1 {
                ghost(glyph, xs[index], 115, side)
            } else {
                self.glyph(glyph, xs[index], 115, side, index == key ? .key : .body)
            }
        }
    }

    func twoFlows(_ rows: [[Glyph]], keys: [Int]) {
        for (row, glyphs) in rows.enumerated() {
            let y = 62 + CGFloat(row) * 106
            chevron(125, y, size: 11)
            chevron(243, y, size: 11)
            for (index, glyph) in glyphs.enumerated() {
                self.glyph(glyph, 66 + CGFloat(index) * 118, y, 78, index == keys[row] ? .key : .body)
            }
        }
    }

    func stateFlow(_ glyphs: [Glyph]) {
        let spots = [at(56, 115), at(184, 52), at(184, 178), at(312, 115)]
        line([spots[0], spots[1], spots[3]])
        line([spots[0], spots[2], spots[3]])
        chevron(114, 87, turn: -26, size: 10)
        chevron(254, 87, turn: 26, size: 10)
        chevron(254, 143, turn: -26, size: 10)
        // 人が確かめて、前の段に戻る
        chevron(114, 143, turn: 206, size: 10)
        for (index, glyph) in glyphs.enumerated() {
            let isHere = index == 1
            dot(spots[index].x, spots[index].y, isHere ? 46 : 37, isHere ? .key : .side)
            self.glyph(glyph, spots[index].x, spots[index].y, isHere ? 56 : 46)
        }
    }

    func cycle(_ center: Glyph, _ around: [Glyph]) {
        stroke(Path(ellipseIn: CGRect(x: 184 - 116, y: 124 - 78, width: 232, height: 156)))
        chevron(284, 85, turn: 49, size: 11)
        chevron(184, 202, turn: 180, size: 11)
        chevron(84, 85, turn: -49, size: 11)
        glyph(center, 184, 126, 84, .key)
        for (glyph, spot) in zip(around, [at(184, 44), at(284, 163), at(84, 163)]) {
            dot(spot.x, spot.y, 34, .side)
            self.glyph(glyph, spot.x, spot.y, 42)
        }
    }
}

// MARK: - つながる

private extension PicturePen {
    func hub(_ center: Glyph, _ around: [Glyph]) {
        let spots = [at(60, 56), at(308, 56), at(60, 176), at(308, 176)]
        for spot in spots { line([at(184, 115), spot]) }
        for (glyph, spot) in zip(around, spots) { self.glyph(glyph, spot.x, spot.y, 70) }
        dot(184, 115, 58, .side)
        glyph(center, 184, 115, 78, .key)
    }

    func fan(_ hero: Glyph, _ others: [Glyph], heroX: CGFloat, sideX: CGFloat) {
        let ys: [CGFloat] = others.count == 2 ? [62, 168] : [40, 115, 190]
        for y in ys { line([at(heroX, 115), at(sideX, y)]) }
        for (glyph, y) in zip(others, ys) { self.glyph(glyph, sideX, y, others.count == 2 ? 84 : 64) }
        glyph(hero, heroX, 115, 134, .key)
    }

    func call(_ hero: Glyph, _ tools: [Glyph], key: Int) {
        arrow(from: 150, to: 226, y: 115)
        glyph(hero, 84, 115, 118)
        for (index, glyph) in tools.enumerated() {
            let y = 43 + CGFloat(index) * 72, isCalled = index == key
            panel(isCalled ? 248 : 262, y - (isCalled ? 36 : 27), isCalled ? 92 : 64, isCalled ? 72 : 54,
                  isCalled ? .key : .side, radius: 14)
            self.glyph(glyph, 294, y, isCalled ? 54 : 38)
        }
    }

    func relations(_ glyphs: [Glyph]) {
        let spots = [at(66, 60), at(192, 48), at(312, 92), at(104, 176), at(238, 178)]
        for (from, to) in [(0, 1), (1, 2), (0, 3), (3, 4), (1, 4), (2, 4)] {
            line([spots[from], spots[to]], ink, width: 14)
        }
        for (from, to) in [(0, 1), (1, 2), (0, 3), (3, 4), (1, 4), (2, 4)] {
            line([spots[from], spots[to]], face(.key), width: 6)
        }
        for (glyph, spot) in zip(glyphs, spots) {
            dot(spot.x, spot.y, 36, .side)
            self.glyph(glyph, spot.x, spot.y, 46)
        }
    }

    func mass(_ many: Glyph, _ one: Glyph) {
        for spot in [at(40, 48), at(98, 36), at(62, 108), at(122, 98), at(36, 170), at(96, 176)] {
            glyph(many, spot.x, spot.y, 62)
        }
        chevron(172, 115, size: 16)
        glyph(one, 274, 115, 152, .key)
    }
}

// MARK: - 比べる、重ねる

private extension PicturePen {
    func versus(_ left: Glyph, _ right: Glyph, key: Int) {
        // 枠が縦や横に長いときも、端まで塗る
        let half = Path {
            $0.addLines([at(274, -230), at(900, -230), at(900, 460), at(94, 460)])
            $0.closeSubpath()
        }
        context.fill(half, with: .color(isShadow ? face(.side) : Color(rgb: style == .night ? tone.dark : tone.deep)))
        glyph(left, 90, 115, 122, key == 0 ? .key : .body)
        glyph(right, 278, 115, 122, key == 1 ? .key : .body)
    }

    func pair(_ main: Glyph, _ mark: Glyph) {
        glyph(main, 160, 112, 172)
        dot(262, 160, 52, .side)
        glyph(mark, 262, 160, 66, .key)
    }

    func stack(_ glyphs: [Glyph], key: Int) {
        for (index, glyph) in glyphs.enumerated() {
            let y = 172 - CGFloat(index) * 62
            func plate(_ drop: CGFloat) -> Path {
                Path {
                    $0.addLines([at(184, y - 34 + drop), at(340, y + drop), at(184, y + 34 + drop), at(28, y + drop)])
                    $0.closeSubpath()
                }
            }
            context.fill(plate(9), with: .color(ink))
            context.fill(plate(0), with: .color(face(index == key ? .key : index == 2 ? .body : .side)))
            stroke(plate(0), ink, width: 5)
            // 上の板に隠れない、手前の角に置く
            self.glyph(glyph, 184, y + 7, 46, index == 2 ? .side : .body)
        }
    }

    func cards(_ glyphs: [Glyph], key: Int) {
        for (index, glyph) in glyphs.enumerated() {
            let x = 98 + CGFloat(index % 2) * 172, y = 62 + CGFloat(index / 2) * 106
            panel(x - 76, y - 44, 152, 88, index == key ? .key : .side, radius: 18)
            self.glyph(glyph, x, y, 66)
        }
    }

    func twin(_ glyph: Glyph) {
        self.glyph(glyph, 86, 115, 132)
        ghost(glyph, 282, 115, 132, .key)
        arrow(from: 164, to: 204, y: 96)
        arrow(from: 204, to: 164, y: 138)
    }

    func lakehouse(_ glyph: Glyph) {
        let lake = Path(ellipseIn: CGRect(x: 34, y: 132, width: 300, height: 82))
        context.fill(lake, with: .color(face(.side)))
        stroke(lake, ink, width: 5)
        for (x, y) in [(CGFloat(60), CGFloat(170)), (256, 176), (150, 196)] { wave(x, y) }
        self.glyph(glyph, 184, 94, 138, .key)
    }

    /// 水面の小さな波。
    private func wave(_ x: CGFloat, _ y: CGFloat) {
        let path = Path {
            $0.move(to: at(x, y))
            $0.addQuadCurve(to: at(x + 26, y), control: at(x + 13, y - 13))
            $0.addQuadCurve(to: at(x + 52, y), control: at(x + 39, y + 13))
        }
        stroke(path, isShadow || style == .night ? wire : Color(rgb: tone.deep), width: 6)
    }

    func sealed(lock: Glyph, talk: Glyph) {
        arrow(from: 126, to: 168, y: 94)
        arrow(from: 168, to: 126, y: 138)
        glyph(talk, 70, 115, 96)
        panel(188, 30, 156, 170, .side, radius: 20)
        glyph(lock, 266, 112, 112, .key)
    }
}

// MARK: - 文章

private extension PicturePen {
    func split(_ tool: Glyph) {
        panel(34, 34, 112, 162, .side)
        text(54, 58, [72, 72, 50, 72, 72, 44, 72], gap: 18, on: .side)
        glyph(tool, 178, 115, 76, .key)
        for (index, y) in [CGFloat(28), 91, 154].enumerated() {
            let x = 230 + CGFloat(index % 2) * 14
            panel(x, y, 104, 50, turn: [-4, 3, -3][index])
            text(x + 16, y + 14, [70, 48], gap: 15)
        }
    }

    func splitWays() {
        let ways: [[CGFloat]] = [[34, 34, 34, 34], [68, 34, 34], [50, 86], [24, 56, 56]]
        for (column, heights) in ways.enumerated() {
            var y: CGFloat = 32
            for (index, height) in heights.enumerated() {
                let role: Role = column == 2 && index == 0 ? .key : index % 2 == 0 || column == 2 ? .body : .side
                panel(26 + CGFloat(column) * 82, y, 68, height, role, radius: 7)
                y += height + 10
            }
        }
    }

    func rank(_ mark: Glyph) {
        for (index, width) in [CGFloat(224), 186, 154].enumerated() {
            panel(104, 24 + CGFloat(index) * 48, width, 36, index == 0 ? .key : .body)
        }
        panel(104, 168, 122, 36, dashed: true)
        let path = Path {
            $0.move(to: at(88, 186))
            $0.addCurve(to: at(84, 43), control1: at(24, 176), control2: at(24, 56))
        }
        stroke(path, width: 9)
        chevron(84, 43, turn: -8, size: 14)
        glyph(mark, 304, 42, 28)
    }

    func tokens(_ words: [String], key: Int) {
        panel(74, 22, 220, 58, .side, radius: 14)
        word(words.joined(), 184, 51, 28, on: .side)
        chevron(184, 104, turn: 90)
        // 文字の数に合わせた幅で、枠の中央に並べる
        let widths = words.map { 24 + CGFloat($0.count) * 28 }
        var x = 184 - (widths.reduce(0, +) + CGFloat(words.count - 1) * 8) / 2
        for (index, word) in words.enumerated() {
            let role: Role = index == key ? .key : .body
            panel(x, index % 2 == 0 ? 132 : 140, widths[index], 64, role, radius: 14, turn: index % 2 == 0 ? -3 : 3)
            self.word(word, x + widths[index] / 2, index % 2 == 0 ? 164 : 172, 28, on: role)
            x += widths[index] + 8
        }
    }

    func window() {
        for (index, width) in [CGFloat(288), 250, 0, 0, 0, 230, 288].enumerated() where width > 0 {
            line([at(44, 26 + CGFloat(index) * 29), at(36 + width, 26 + CGFloat(index) * 29)])
        }
        panel(22, 70, 324, 92, .key, radius: 16)
        text(46, 88, [276, 250, 276], gap: 24, on: .key)
    }

    func talk(_ person: Glyph) {
        panel(108, 28, 176, 74, radius: 26)
        text(134, 52, [124, 84])
        panel(84, 126, 178, 76, .key, radius: 26)
        text(110, 150, [124, 90], on: .key)
        glyph(person, 58, 66, 76)
        glyph(person, 312, 164, 76)
    }

    func falseTalk(_ ghost: Glyph) {
        panel(30, 28, 178, 74, radius: 26)
        text(56, 52, [124, 84])
        panel(136, 124, 202, 78, .side, radius: 26)
        text(226, 148, [86, 58], on: .side)
        glyph(ghost, 172, 154, 104, .key, turn: -6)
    }
}

// MARK: - 調べる、見張る

private extension PicturePen {
    func network() {
        let layers: [[CGFloat]] = [[62, 115, 168], [38, 90, 142, 194], [38, 90, 142, 194], [115]]
        let xs: [CGFloat] = [48, 138, 228, 318]
        for column in 0..<3 {
            for from in layers[column] {
                for to in layers[column + 1] { line([at(xs[column], from), at(xs[column + 1], to)], width: 3) }
            }
        }
        for (column, ys) in layers.enumerated() {
            for y in ys {
                dot(xs[column], y, column == 3 ? 32 : 18, column == 3 ? .key : column == 0 ? .body : .side)
            }
        }
    }

    /// 軸と、離れた所の2つの集まり。
    private func map() {
        line([at(44, 24), at(44, 204), at(332, 204)], width: 6)
        for (x, y) in [(CGFloat(84), CGFloat(154)), (112, 172), (100, 128), (140, 152), (292, 150), (314, 176), (270, 174)] {
            dot(x, y, 13, .side)
        }
    }

    private var near: [CGPoint] { [at(206, 66), at(240, 52), at(232, 90), at(198, 98)] }

    func cluster(_ example: Glyph) {
        map()
        for spot in near { dot(spot.x, spot.y, 14, .key) }
        glyph(example, 298, 62, 68)
    }

    func nearby() {
        map()
        for spot in near { dot(spot.x, spot.y, 13) }
        for (color, extra) in [(ink, CGFloat(9)), (face(.key), 0)] {
            ring(219, 77, 59, color: color, width: 11 + extra)
            line([at(264, 122), at(298, 152)], color, width: 15 + extra)
        }
    }

    func plan(_ glyph: Glyph) {
        for index in 0..<9 {
            let x = 92 + CGFloat(index % 3) * 92, y = 42 + CGFloat(index / 3) * 73, isTried = [0, 4, 8].contains(index)
            panel(x - 40, y - 31, 80, 62, isTried ? .body : .side)
            if isTried { self.glyph(glyph, x, y, 52, .key) }
        }
    }

    func nextTrial(_ flag: Glyph) {
        // 試した点では幅が狭く、離れるほど広がる予想
        let band = Path {
            $0.move(to: at(24, 150))
            $0.addQuadCurve(to: at(74, 164), control: at(52, 150))
            $0.addQuadCurve(to: at(142, 124), control: at(106, 116))
            $0.addCurve(to: at(312, 158), control1: at(186, 22), control2: at(266, 22))
            $0.addLine(to: at(344, 144))
            $0.addLine(to: at(344, 190))
            $0.addLine(to: at(312, 158))
            $0.addCurve(to: at(142, 124), control1: at(262, 160), control2: at(186, 172))
            $0.addQuadCurve(to: at(74, 164), control: at(112, 170))
            $0.addQuadCurve(to: at(24, 186), control: at(52, 186))
            $0.closeSubpath()
        }
        context.fill(band, with: .color(style == .night ? wire.opacity(0.4) : face(.side)))
        let guess = Path {
            $0.move(to: at(24, 168))
            $0.addQuadCurve(to: at(74, 164), control: at(52, 172))
            $0.addQuadCurve(to: at(142, 124), control: at(110, 146))
            $0.addCurve(to: at(312, 158), control1: at(186, 92), control2: at(262, 92))
            $0.addLine(to: at(344, 168))
        }
        stroke(guess, ink, width: 6)
        for spot in [at(74, 164), at(142, 124), at(312, 158)] { dot(spot.x, spot.y, 13) }
        line([at(226, 110), at(226, 206)], ink, width: 5, dash: [2, 11])
        line([at(24, 208), at(344, 208)], width: 6)
        glyph(flag, 226 + 26, 104 - 32, 78, .key)
    }

    func scan(_ glyph: Glyph) {
        for index in 0..<6 {
            let isFound = index == 4
            self.glyph(glyph, 88 + CGFloat(index % 3) * 96, 62 + CGFloat(index / 3) * 98,
                       isFound ? 76 : 66, isFound ? .key : .body)
        }
        for (dx, dy) in [(CGFloat(-1), CGFloat(-1)), (1, -1), (-1, 1), (1, 1)] {
            let corner = at(184 + dx * 52, 160 + dy * 50)
            line([at(corner.x - dx * 22, corner.y), corner, at(corner.x, corner.y - dy * 22)],
                 isShadow ? ink : .white, width: 8)
        }
    }

    func signal(_ bell: Glyph) {
        panel(26, 34, 316, 162, .side, radius: 16)
        // ほとんど平らな線の、小さな乱れ
        line([at(48, 148), at(150, 148), at(164, 136), at(178, 160), at(192, 142), at(204, 148), at(318, 148)], ink, width: 8)
        ring(178, 148, 32, color: ink, width: 5)
        glyph(bell, 262, 84, 100, .key, turn: 8)
    }

    func repair(machine: Glyph, tool: Glyph) {
        panel(20, 58, 132, 114, .side, radius: 14)
        line([at(38, 146), at(66, 142), at(88, 148), at(110, 122), at(134, 86)], ink, width: 7)
        chevron(176, 115)
        glyph(machine, 268, 108, 150)
        glyph(tool, 306, 156, 98, .key)
    }

    func rails(_ glyph: Glyph) {
        for y in [CGFloat(44), 186] {
            panel(-20, y - 13, 408, 26, .key, radius: 6)
            for x in stride(from: CGFloat(20), to: 370, by: 82) { panel(x, y - 24, 16, 48, .side, radius: 5) }
        }
        line([at(30, 116), at(340, 116)], width: 6, dash: [16, 16])
        self.glyph(glyph, 184, 112, 100)
    }

    func explore(_ glyph: Glyph) {
        for y in [CGFloat(20), 154] {
            panel(22, y, 88, 56, .side)
            panel(126, y, 66, 56, .side)
            panel(212, y, 56, 56, dashed: true)
            panel(286, y, 62, 56, dashed: true)
        }
        line([at(26, 115), at(150, 115)], dash: [2, 14])
        // 見えている先
        for radius in [CGFloat(66), 88] {
            stroke(Path {
                $0.addArc(
                    center: at(186, 115), radius: radius, startAngle: .degrees(-24), endAngle: .degrees(24),
                    clockwise: false)
            })
        }
        self.glyph(glyph, 186, 113, 84, .key)
    }
}
