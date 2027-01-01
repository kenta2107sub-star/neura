import NeuraCore
import SwiftUI

/// 記事の分類の記号。分類の名前は、使う側が文字で出す。
@MainActor
struct CategoryTile: View {
    let category: ArticleCategory?

    var body: some View {
        Image(systemName: Self.symbol(for: category))
            // 飾りなので、文字サイズの設定に合わせず、題名の幅を残す
            .font(.system(size: 21))
            .foregroundStyle(.black)
            .frame(width: 48, height: 48)
            .background(CategoryTone(category).color, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityHidden(true)
    }

    static func symbol(for category: ArticleCategory?) -> String {
        switch category {
        case .useCase: "lightbulb"
        case .research: "flask"
        case .tool: "wrench.and.screwdriver"
        case .news: "newspaper"
        case nil: "doc.text"
        }
    }
}
