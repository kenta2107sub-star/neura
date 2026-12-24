import NeuraCore
import SwiftUI

/// 記事の分類。
@MainActor
struct CategoryLabel: View {
    let category: ArticleCategory

    var body: some View {
        Text(category.rawValue)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color(uiColor: .secondarySystemFill), in: Capsule())
    }
}
