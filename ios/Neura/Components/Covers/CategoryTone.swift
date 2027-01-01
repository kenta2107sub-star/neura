import NeuraCore
import SwiftUI

/// 記事の分類の色（設計書 8-8）。Web サイトと同じ色で、ライトとダークで変えない。
struct CategoryTone {
    /// 分類がない記事は、色の付かない灰色にする。
    private let rgb: (Double, Double, Double)

    init(_ category: ArticleCategory?) {
        rgb = switch category {
        case .news: (0x60, 0xA5, 0xFA)
        case .research: (0xC0, 0x84, 0xFC)
        case .useCase: (0x34, 0xD3, 0x99)
        case .tool: (0xFB, 0xBF, 0x24)
        case nil: (0x9A, 0xA4, 0xB8)
        }
    }

    /// 分類の色。上に置く文字は黒。
    var color: Color { level(0.5) }

    /// 0 が記事の画面の地、0.5 が分類の色、1 が白に近い色。
    func level(_ value: Double) -> Color {
        let night = (Double(0x07), Double(0x09), Double(0x0F))
        return value < 0.5
            ? Self.mix(night, rgb, value * 2) : Self.mix(rgb, (255, 255, 255), (value - 0.5) * 1.5)
    }

    private static func mix(
        _ from: (Double, Double, Double), _ to: (Double, Double, Double), _ amount: Double
    ) -> Color {
        func part(_ a: Double, _ b: Double) -> Double { (a * (1 - amount) + b * amount) / 255 }
        return Color(red: part(from.0, to.0), green: part(from.1, to.1), blue: part(from.2, to.2))
    }
}
