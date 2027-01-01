import NeuraCore
import SwiftUI

/// 絵の5つの色。値は 0xRRGGBB。用語は分野、記事は分類で決まる（設計書 8-8）。
struct PictureTone {
    /// 絵の中の「その用語の肝」。
    static let key: UInt32 = 0xFFD24A

    /// 絵の地。
    let fill: UInt32
    let light: UInt32
    let deep: UInt32
    /// 影の絵の地。
    let pale: UInt32
    /// ダークの地と、ライトの線。
    let dark: UInt32

    init(_ field: TermField) {
        self = switch field {
        case .basics: Self(0x2560F3, 0x98BCFF, 0x093ED1, 0xE7F0FF, 0x0A2A6B)
        case .data: Self(0x007885, 0x8BC5CC, 0x005966, 0xE5F2F3, 0x003B48)
        case .agents: Self(0x7647F9, 0xBAB2FF, 0x5D1DD7, 0xEEEDFF, 0x33207A)
        case .design: Self(0xC03187, 0xF1A5CA, 0x9C0069, 0xFDEAF2, 0x5A1040)
        case .materials: Self(0xB44E00, 0xF0AC80, 0x922E00, 0xFDEBE0, 0x5C2405)
        case .robotics: Self(0x007E31, 0x91C89A, 0x005E0D, 0xE5F2E6, 0x0C4020)
        }
    }

    /// 分類の色（`CategoryTone`）を、白と黄色の絵が見える濃さにしたもの。
    init(_ category: ArticleCategory?) {
        self = switch category {
        case .news: Self(0x1D5FC0, 0x9CC4FA, 0x144A9A, 0xE6F0FE, 0x0C2B5C)
        case .research: Self(0x7A35C4, 0xD2B0F7, 0x5F229F, 0xF3EAFD, 0x361460)
        case .useCase: Self(0x0B7A55, 0x8FD6BA, 0x075C40, 0xE4F5EE, 0x063D2B)
        case .tool: Self(0x9A5B00, 0xF0C67E, 0x7A4700, 0xFCF1DD, 0x4A2B00)
        case nil: Self(0x4F5A70, 0xB9C1D1, 0x3B4458, 0xECEEF3, 0x232A38)
        }
    }

    /// 絵の地の、始まりと終わりの色。
    func ground(_ style: PictureStyle) -> (start: UInt32, end: UInt32) {
        switch style {
        case .book: (fill, fill)
        case .night: (blend(0x0B0F1C, fill, 0.75), blend(0x0B0F1C, dark, 0.7))
        }
    }

    private init(_ fill: UInt32, _ light: UInt32, _ deep: UInt32, _ pale: UInt32, _ dark: UInt32) {
        self.fill = fill
        self.light = light
        self.deep = deep
        self.pale = pale
        self.dark = dark
    }
}

/// `from` に `to` を `amount`（0〜1）だけ混ぜた色。
func blend(_ from: UInt32, _ to: UInt32, _ amount: Double) -> UInt32 {
    [16, 8, 0].reduce(UInt32(0)) { result, shift in
        let a = Double(from >> UInt32(shift) & 0xFF), b = Double(to >> UInt32(shift) & 0xFF)
        return result | UInt32((a + (b - a) * amount).rounded()) << UInt32(shift)
    }
}

extension Color {
    /// `rgb` は 0xRRGGBB。
    init(rgb: UInt32) {
        self.init(
            .sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255)
    }
}
