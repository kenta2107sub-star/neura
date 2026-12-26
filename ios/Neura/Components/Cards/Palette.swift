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
        let tone = PictureTone(field)
        fill = Color(rgb: tone.fill)
        light = Color(rgb: tone.light)
        deep = Color(rgb: tone.deep)
        tint = Color(light: tone.pale, dark: tone.dark)
        ground = Color(light: tone.light, dark: tone.dark)
        title = Color(light: tone.deep, dark: tone.light)
    }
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
    /// 一番すすめるボタンの地。ダークは絵と同じ黄色。
    static let primary = Color(light: 0x0C1020, dark: PictureTone.key)
    static let onPrimary = Color(light: 0xFFFFFF, dark: 0x0C1020)
    /// 選んでいるタブ。ダークは黄色（設計書 8-8）。
    static let tab = Color(light: 0x1F5FBF, dark: PictureTone.key)
    /// 補足の文字。
    static let note = Color(light: 0x5A6172, dark: 0xAEB6CA)
    /// 記事の一覧と記事の画面の地。ライトでも変えない。
    static let night = Color(rgb: 0x07090F)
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
