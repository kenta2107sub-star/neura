import SwiftUI

/// 絵の描き方。ライトは「図鑑」、ダークは「夜の展示室」（設計書 8-8）。
enum PictureStyle {
    case book, night

    init(_ scheme: ColorScheme) {
        self = scheme == .dark ? .night : .book
    }
}

private struct PictureStyleKey: EnvironmentKey {
    static let defaultValue = PictureStyle.book
}

extension EnvironmentValues {
    /// 記事の画面は、中の部品をいつもダークにするので、`colorScheme` とは別に `RootView` から渡す。
    var pictureStyle: PictureStyle {
        get { self[PictureStyleKey.self] }
        set { self[PictureStyleKey.self] = newValue }
    }
}
