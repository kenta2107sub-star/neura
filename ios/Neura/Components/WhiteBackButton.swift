import SwiftUI

extension View {
    /// 表示している間だけ、戻るボタンを白くする。いつも黒い地の、記事の画面に付ける。
    ///
    /// 戻るボタンの色は `NavigationStack` の `tint` で決まり、開いた画面の `tint` では変わらない。
    /// 開いた画面から `ScreenPath` に知らせ、`NavigationStack` の側で `backTint` を使って変える。
    @MainActor func whiteBackButton() -> some View {
        modifier(WhiteBackButton())
    }
}

@MainActor
private struct WhiteBackButton: ViewModifier {
    @Environment(ScreenPath.self) private var screens

    func body(content: Content) -> some View {
        // 次の画面が出てから前の画面が消えるので、数で数える
        content
            .onAppear { screens.darkScreens += 1 }
            .onDisappear { screens.darkScreens -= 1 }
    }
}
