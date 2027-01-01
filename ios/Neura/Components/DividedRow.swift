import NeuraCore
import SwiftUI

/// 上に線を引いた1行。`List` の外で、記事や出典を縦に並べるときに使う。
@MainActor
struct DividedRow<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(Palette.separator).frame(height: 0.5)
            content
                // 一覧の外では、押せる文字の色と中央寄せになるのを防ぐ
                .buttonStyle(.plain)
                .multilineTextAlignment(.leading)
                .padding(.vertical, 10)
        }
    }
}

/// 線で区切った記事の並び。`appDestinations()` を付けた画面の中で使う。
@MainActor
struct DividedArticleRows: View {
    let articles: [LibraryArticle]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(articles) { article in
                DividedRow { ArticleRow(article: article) }
            }
        }
    }
}
