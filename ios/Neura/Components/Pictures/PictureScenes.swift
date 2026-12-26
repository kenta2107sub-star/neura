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
        case .versus(let left, let right): versus(left, right)
        case .blueprints: blueprints()
        case .pair(let main, let mark): pair(main, mark)
        case .stack(let glyphs): stack(glyphs, narrowing: 0)
        case .pyramid(let glyphs): stack(glyphs, narrowing: 44)
        case .cards(let glyphs): cards(glyphs)
        case .twin(let glyph): twin(glyph)
        case .lakehouse(let glyph): lakehouse(glyph)
        case .sealed(let model, let lock, let talk): sealed(model, lock: lock, talk: talk)
        case .release(let screen, let hero): release(screen, hero)
        case .team(let goal, let member, let roles): team(goal, member, roles)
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
        let start = at(56, 84), here = at(184, 84), check = at(184, 188), goal = at(312, 84)
        line([start, goal])
        chevron(112, 84, size: 10)
        chevron(256, 84, size: 10)
        // 人が確かめて、前の段に戻る
        line([here, check])
        chevron(184, 143, turn: 90, size: 10)
        stroke(Path {
            $0.move(to: check)
            $0.addLine(to: at(86, 188))
            $0.addQuadCurve(to: at(56, 158), control: at(56, 188))
            $0.addLine(to: start)
        })
        chevron(56, 134, turn: -90, size: 10)
        for (glyph, spot) in zip(glyphs, [start, here, check, goal]) {
            let isHere = spot == here
            dot(spot.x, spot.y, isHere ? 48 : 37, isHere ? .key : .side)
            self.glyph(glyph, spot.x, spot.y, isHere ? 60 : 46)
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
        for (glyph, y) in zip(others, ys) { self.glyph(glyph, sideX, y, others.count == 2 ? 96 : 68) }
        glyph(hero, heroX, 115, 134, .key)
    }

    func call(_ hero: Glyph, _ tools: [Glyph], key: Int) {
        arrow(from: 142, to: 216, y: 115)
        glyph(hero, 78, 115, 118)
        for (index, glyph) in tools.enumerated() {
            let y = 38 + CGFloat(index) * 77, isCalled = index == key
            let width: CGFloat = isCalled ? 112 : 88, height: CGFloat = isCalled ? 80 : 60
            panel(294 - width / 2, y - height / 2, width, height, isCalled ? .key : .side, radius: 14)
            self.glyph(glyph, 294, y, isCalled ? 66 : 50)
        }
    }

    func team(_ goal: Glyph, _ member: Glyph, _ roles: [Glyph]) {
        let spots = [at(58, 56), at(310, 56), at(58, 172), at(310, 172)]
        for spot in spots { line([at(184, 115), spot]) }
        for (role, spot) in zip(roles, spots) {
            glyph(member, spot.x, spot.y, 76)
            let x = spot.x < 184 ? spot.x + 40 : spot.x - 40
            dot(x, spot.y + 24, 22, .side)
            glyph(role, x, spot.y + 24, 28)
        }
        dot(184, 115, 52, .side)
        glyph(goal, 184, 115, 74, .key)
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
    func versus(_ left: Glyph, _ right: Glyph) {
        // 枠が縦や横に長いときも、端まで塗る
        let half = Path {
            $0.addLines([at(274, -230), at(900, -230), at(900, 460), at(94, 460)])
            $0.closeSubpath()
        }
        context.fill(half, with: .color(isShadow ? face(.side) : Color(rgb: style == .night ? tone.dark : tone.deep)))
        glyph(left, 90, 115, 122, .key)
        glyph(right, 278, 115, 122, .key)
    }

    func pair(_ main: Glyph, _ mark: Glyph) {
        glyph(main, 160, 112, 172)
        dot(262, 160, 52, .side)
        glyph(mark, 262, 160, 66, .key)
    }

    /// `narrowing` は、1段上がるごとに両端が狭くなる幅。
    func stack(_ glyphs: [Glyph], narrowing: CGFloat) {
        for (index, glyph) in glyphs.enumerated() {
            let inset = 34 + CGFloat(index) * narrowing, y = 156 - CGFloat(index) * 68
            panel(inset, y, 368 - inset * 2, 60, index == 1 ? .body : .side, radius: 14)
            self.glyph(glyph, narrowing > 0 ? 184 : 76, y + 30, 54, .key)
            if narrowing == 0 { text(122, y + 18, [184, 128], on: index == 1 ? .body : .side) }
        }
    }

    func blueprints() {
        for (x, isFine) in [(CGFloat(22), false), (202, true)] {
            panel(x, 30, 144, 170, .side, radius: 14)
            for (dx, dy, width, height) in [
                (CGFloat(14), CGFloat(16), CGFloat(116), CGFloat(44)), (14, 72, 52, 82), (78, 72, 52, 82),
            ] {
                panel(x + dx, 30 + dy, width, height, isFine ? .key : .body, radius: 6)
                guard isFine else { continue }
                let lines = Array(repeating: width - 22, count: height > 60 ? 4 : 2)
                text(x + dx + 11, 30 + dy + 10, lines, gap: 17, on: .key)
            }
        }
        chevron(184, 115, size: 12)
    }

    func cards(_ glyphs: [Glyph]) {
        for (index, glyph) in glyphs.enumerated() {
            let x = 98 + CGFloat(index % 2) * 172, y = 62 + CGFloat(index / 2) * 106
            panel(x - 76, y - 44, 152, 88, .side, radius: 18)
            self.glyph(glyph, x, y, 70, .key)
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

    func sealed(_ model: Glyph, lock: Glyph, talk: Glyph) {
        arrow(from: 120, to: 162, y: 94)
        arrow(from: 162, to: 120, y: 138)
        glyph(talk, 66, 115, 92)
        panel(182, 18, 166, 194, .side, radius: 20)
        glyph(model, 256, 108, 132)
        dot(320, 176, 42, .side)
        glyph(lock, 320, 175, 56, .key)
    }

    func release(_ screen: Glyph, _ hero: Glyph) {
        glyph(screen, 102, 118, 170)
        ghost(hero, 102, 98, 72)
        chevron(200, 115, size: 15)
        glyph(hero, 288, 111, 134, .key)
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
            let x = 26 + CGFloat(column) * 82
            var y: CGFloat = 32
            for (index, height) in heights.enumerated() {
                // 1つの文書から分けた、最初の1つ
                let role: Role = index == 0 ? .key : .body, count = max(1, Int(height / 17) - (height > 60 ? 1 : 0))
                panel(x, y, 68, height, role, radius: 7)
                let top = y + (height - CGFloat(count - 1) * 15 - 7) / 2
                text(x + 11, top, Array(repeating: 46, count: count), gap: 15, on: role)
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
        panel(104, 28, 206, 74, radius: 26)
        word("こんにちは", 207, 65, 30, on: .body)
        panel(58, 126, 206, 76, .key, radius: 26)
        word("Hello", 161, 164, 38, on: .key)
        glyph(person, 54, 66, 76)
        glyph(person, 314, 164, 76)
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
            let x = 92 + CGFloat(index % 3) * 92, y = 42 + CGFloat(index / 3) * 73, isTried = index % 2 == 0
            panel(x - 40, y - 31, 80, 62, isTried ? .body : .side)
            if isTried { self.glyph(glyph, x, y, 52, .key) }
        }
    }

    func nextTrial(_ tool: Glyph) {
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
        glyph(tool, 226, 62, 88, .key)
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
        panel(26, 26, 316, 178, .side, radius: 16)
        // ほとんど平らな線の小さな乱れと、このままだと起こる故障
        line([at(48, 164), at(88, 164), at(102, 152), at(116, 176), at(130, 158), at(142, 164), at(186, 164)], ink, width: 8)
        line([at(204, 162), at(248, 150), at(286, 108), at(314, 52)], ink, width: 7, dash: [2, 14])
        ring(116, 164, 30, color: ink, width: 5)
        glyph(bell, 128, 84, 92, .key, turn: 8)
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
