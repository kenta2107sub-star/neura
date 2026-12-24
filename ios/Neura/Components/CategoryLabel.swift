import NeuraCore
import SwiftUI

/// 記事の分類。色は使う側で決める。
@MainActor
struct CategoryLabel: View {
    let category: ArticleCategory

    var body: some View {
        Label(category.rawValue, systemImage: CategoryTile.symbol(for: category))
    }
}
