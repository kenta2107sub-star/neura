import SafariServices
import SwiftUI

/// アプリの中で Web ページを開く。`url` は `http` か `https` に限る（ほかは iOS がアプリを終了させる）。
@MainActor
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
