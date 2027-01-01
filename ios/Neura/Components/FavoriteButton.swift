import NeuraCore
import SwiftUI

/// 記事をお気に入りに加える、または外すボタン。
@MainActor
struct FavoriteButton: View {
    let articleID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Button { model.toggleFavorite(articleID) } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(isFavorite ? "お気に入りから外す" : "お気に入りに追加")
        .accessibilityIdentifier("favorite-\(articleID)")
    }

    private var isFavorite: Bool { model.favorites.contains(articleID) }
}
