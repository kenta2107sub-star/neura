import Observation
import SwiftUI

enum AppTab: Hashable {
    case today, articles, terms
}

/// 表示中のタブ。通知からも変える。
@MainActor @Observable
final class AppNavigation {
    var tab = AppTab.today
    /// 通知から開いた回数。変わったら、新しい記事を取りに行く。
    private(set) var noticeCount = 0

    func openFromNotice() {
        tab = .today
        noticeCount += 1
    }
}

/// 1つのタブの中で開いている画面の並び。
///
/// 押した後の処理で画面を開くときは、`navigationDestination(item:)` ではなく `open(_:)` を使う。
/// `NavigationLink(value:)` と混ぜると、開いた画面から次の画面へ進めない（iOS 17.2 で確認）。
@MainActor @Observable
final class ScreenPath {
    var path = NavigationPath()
    /// 表示中の、いつも黒い地の画面の数。`whiteBackButton()` が変える。
    var darkScreens = 0

    /// 戻るボタンの色。用語の画面の分野の色の上では、青い文字が読みにくいので黒（ダークでは白）にする。
    var backTint: Color { darkScreens > 0 ? .white : Palette.ink }

    func open(_ route: AppRoute) { path.append(route) }
}
