import NeuraCore
import SwiftUI
import UIKit

/// 分野の色（設計書 8-8）。絵柄の3色は、ダークでも変えない。
struct FieldPalette {
    /// 絵柄の地。
    let fill: Color
    let light: Color
    let deep: Color
    /// 「？」の地。
    let tint: Color
    /// 画面の背景。
    let ground: Color
    /// 用語名の文字。
    let title: Color

    init(_ field: TermField) {
        switch field {
        case .basics: self = Self.basics
        case .data: self = Self.data
        case .agents: self = Self.agents
        case .design: self = Self.design
        case .materials: self = Self.materials
        case .robotics: self = Self.robotics
        }
    }

    private init(fill: UInt32, light: UInt32, deep: UInt32, tint: UInt32, darkGround: UInt32) {
        self.fill = Color(rgb: fill)
        self.light = Color(rgb: light)
        self.deep = Color(rgb: deep)
        self.tint = Color(light: tint, dark: darkGround)
        ground = Color(light: light, dark: darkGround)
        title = Color(light: deep, dark: light)
    }

    private static let basics = Self(
        fill: 0x2560F3, light: 0x98BCFF, deep: 0x093ED1, tint: 0xE7F0FF, darkGround: 0x0A2A6B)
    private static let data = Self(
        fill: 0x007885, light: 0x8BC5CC, deep: 0x005966, tint: 0xE5F2F3, darkGround: 0x003B48)
    private static let agents = Self(
        fill: 0x7647F9, light: 0xBAB2FF, deep: 0x5D1DD7, tint: 0xEEEDFF, darkGround: 0x33207A)
    private static let design = Self(
        fill: 0xC03187, light: 0xF1A5CA, deep: 0x9C0069, tint: 0xFDEAF2, darkGround: 0x5A1040)
    private static let materials = Self(
        fill: 0xB44E00, light: 0xF0AC80, deep: 0x922E00, tint: 0xFDEBE0, darkGround: 0x5C2405)
    private static let robotics = Self(
        fill: 0x007E31, light: 0x91C89A, deep: 0x005E0D, tint: 0xE5F2E6, darkGround: 0x0C4020)
}

/// 分野によらない色。
enum Palette {
    static let page = Color(light: 0xFFFFFF, dark: 0x0C1020)
    /// 設定の画面の地。行の囲み（`card`）が見える色。
    static let form = Color(light: 0xEEF0F5, dark: 0x0C1020)
    static let card = Color(light: 0xFFFFFF, dark: 0x1B2338)
    /// 要点や箇条書きの囲み。
    static let box = Color(light: 0xEEF0F5, dark: 0x1B2338)
    static let ink = Color(light: 0x0C1020, dark: 0xFFFFFF)
    /// `ink` の地に置く文字。
    static let onInk = Color(light: 0xFFFFFF, dark: 0x0C1020)
    /// 補足の文字。
    static let note = Color(light: 0x5A6172, dark: 0xAEB6CA)
    /// 記事の色。上の文字は白。
    static let navy = Color(light: 0x1B2F66, dark: 0x23396F)
    static let separator = Color(light: 0x0C1020, dark: 0xFFFFFF, lightOpacity: 0.18, darkOpacity: 0.2)
    /// 「覚えた」の地。上の文字は白。
    static let remembered = Color(rgb: 0x007E31)
    static let forgotText = Color(light: 0x9C0069, dark: 0xF1A5CA)
    static let unsureText = Color(light: 0x922E00, dark: 0xF0AC80)
    /// 取り消せない操作の文字。
    static let destructive = Color(light: 0xC4161C, dark: 0xFF8A80)
    static let shadow = Color(rgb: 0x081428)
}

private extension Color {
    init(rgb: UInt32) {
        self.init(uiColor: UIColor(rgb: rgb))
    }

    init(light: UInt32, dark: UInt32, lightOpacity: CGFloat = 1, darkOpacity: CGFloat = 1) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(rgb: dark, opacity: darkOpacity) : UIColor(rgb: light, opacity: lightOpacity)
        })
    }
}

private extension UIColor {
    /// `rgb` は 0xRRGGBB。
    convenience init(rgb: UInt32, opacity: CGFloat = 1) {
        self.init(
            red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255, alpha: opacity)
    }
}
