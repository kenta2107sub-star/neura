import Observation
import SwiftUI

enum AppTab: Hashable {
    case today, articles, terms
}

/// 表示中のタブ。通知からも変える。
@MainActor @Observable
final class AppNavigation {
    var tab = AppTab.today
}

/// 1つのタブの中で開いている画面の並び。
///
/// 押した後の処理で画面を開くときは、`navigationDestination(item:)` ではなく `open(_:)` を使う。
/// `NavigationLink(value:)` と混ぜると、開いた画面から次の画面へ進めない（iOS 17.2 で確認）。
@MainActor @Observable
final class ScreenPath {
    var path = NavigationPath()

    func open(_ route: AppRoute) { path.append(route) }
}
