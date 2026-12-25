import NeuraCore
import SwiftUI

/// 記事の表紙の絵。色は分類、形と並びはタイトルで決まり、同じ記事はいつも同じ絵になる。
/// 枠いっぱいに描く。飾りなので読み上げない。
@MainActor
struct CoverArt: View {
    let article: Article
    /// 絵の中心。枠の幅と高さを1とした位置。
    var focus = UnitPoint(x: 0.62, y: 0.46)

    var body: some View {
        let (tone, seed, focus) = (CategoryTone(article.category), CoverRandom.seed(for: article.title), focus)
        Canvas { context, size in
            var painter = CoverPainter(
                context: context, size: size, center: CGPoint(x: size.width * focus.x, y: size.height * focus.y),
                tone: tone, random: CoverRandom(seed: seed))
            painter.paint(CoverShape.allCases[Int(seed % UInt64(CoverShape.allCases.count))])
        }
        .accessibilityHidden(true)
    }
}

enum CoverShape: CaseIterable {
    /// 並ぶ立体、つながる点、広がる波、並ぶ棒、重なる軌道。
    case blocks, network, waves, bars, orbits
}

/// タイトルから決まる乱数。`Hasher` は起動するたびに値が変わるので使わない。
struct CoverRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
        // 似た種から始めたときに、最初の値が似るのを避ける
        for _ in 0..<4 { _ = next() }
    }

    static func seed(for title: String) -> UInt64 {
        title.unicodeScalars.reduce(7) { $0 &* 31 &+ UInt64($1.value) }
    }

    /// 0以上1未満。
    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double((state >> 33) % 10_000) / 10_000
    }
}
