import SwiftUI
import UIKit

extension View {
    /// 表示している間だけ、戻るボタンを白くする。濃い色のナビゲーションバーの画面に付ける。
    ///
    /// 戻るボタンの色は `NavigationStack` の `tint` で決まり、開いた画面の `tint` では変わらない。
    /// 濃い色のバーはほかの画面にはないので、開いた画面の側から変える。
    @MainActor func whiteBackButton() -> some View {
        background { BarTint().allowsHitTesting(false).accessibilityHidden(true) }
    }
}

@MainActor
private struct BarTint: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> BarTintController { BarTintController() }
    func updateUIViewController(_ controller: BarTintController, context: Context) {}
}

private final class BarTintController: UIViewController {
    private var bar: UINavigationBar?
    /// バーに直接付いていた色。上の画面から受け継いでいたときは `nil`。
    private var original: UIColor?

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard bar == nil, let bar = navigationController?.navigationBar else { return }
        self.bar = bar
        original = bar.tintColor == bar.superview?.tintColor ? nil : bar.tintColor
        bar.tintColor = .white
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        bar?.tintColor = original
        bar = nil
    }
}
