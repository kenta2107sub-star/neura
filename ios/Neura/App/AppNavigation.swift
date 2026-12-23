import Observation

enum AppTab: Hashable {
    case today, articles, terms
}

/// 表示中のタブ。通知からも変える。
@MainActor @Observable
final class AppNavigation {
    var tab = AppTab.today
}
