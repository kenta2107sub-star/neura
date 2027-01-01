import NeuraCore
import SwiftUI

/// 本文の後に出す部品。
@MainActor
struct ArticleFooter: View {
    let terms: [Term]
    let url: URL

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            if !terms.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("この記事に出る用語")
                    MiniTermCardRow(terms: terms)
                }
            }
            OriginalArticleButton(url: url)
        }
        .padding(EdgeInsets(top: 10, leading: 20, bottom: 32, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
private struct OriginalArticleButton: View {
    /// 読み込むときに、`http` か `https` であることを確かめてある。
    let url: URL
    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: {
            Text("元の記事を開く").frame(maxWidth: .infinity)
        }
        .buttonStyle(PillButtonStyle(.primary))
        .accessibilityIdentifier("open-original")
        .sheet(isPresented: $isPresented) { SafariView(url: url).ignoresSafeArea() }
    }
}
