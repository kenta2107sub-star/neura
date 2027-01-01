import NeuraCore
import SwiftUI

/// 一覧などから開く画面。どのタブからも、同じ画面を開く。
enum AppRoute: Hashable {
    /// `LibraryArticle.id`。
    case article(String)
    /// `Term.id`。
    case term(String)
}

extension View {
    /// `NavigationLink(value: AppRoute)` の行き先。各タブの `NavigationStack` の一番上の画面に付ける。
    @MainActor func appDestinations() -> some View {
        navigationDestination(for: AppRoute.self) { route in
            Group {
                switch route {
                case .article(let id): ArticleDestination(articleID: id)
                case .term(let id): TermDetailView(termID: id)
                }
            }
            .contentTint()
        }
    }

    /// 押せる文字を、いつもの色にする。各タブの `NavigationStack` は、戻るボタンのために色を変えている。
    @MainActor func contentTint() -> some View {
        tint(Color("AccentColor"))
    }
}

@MainActor
private struct ArticleDestination: View {
    let articleID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let article = model.library.article(id: articleID) {
            ArticleDetailView(article: article)
        } else {
            ContentUnavailableView("記事が見つかりませんでした", systemImage: "newspaper")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.page)
        }
    }
}
