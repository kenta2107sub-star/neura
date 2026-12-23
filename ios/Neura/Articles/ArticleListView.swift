import NeuraCore
import SwiftUI

/// 「記事」タブ。
struct ArticleListView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var filter = ArticleFilter.all
    @State private var search = ArticleSearch()

    var body: some View {
        NavigationStack {
            ArticleResultList(search: search)
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("記事")
                // 検索欄と絞り込みを上に固定するので、題名は小さくする
                .navigationBarTitleDisplayMode(.inline)
                .searchable(
                    text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "タイトルや本文を検索")
                .safeAreaInset(edge: .top, spacing: 0) { ArticleFilterBar(selection: $filter) }
                // 条件が変わると、前の検索は取り消される
                .task(id: query) {
                    guard !model.library.articles.isEmpty else { return }
                    await search.run(query, in: model.library)
                }
                .appDestinations()
        }
    }

    private var query: ArticleQuery {
        ArticleQuery(
            text: text, filter: filter, favorites: model.favorites, contentVersion: model.contentVersion)
    }
}

/// 配信日ごとの一覧。
private struct ArticleResultList: View {
    let search: ArticleSearch
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.lastUpdateFailed, !model.library.articles.isEmpty {
                UpdateFailureNotice()
            }
            ForEach(search.sections ?? []) { section in
                Section {
                    ForEach(section.articles) { ArticleRow(article: $0) }
                } header: {
                    Text(section.day.displayText(today: model.todayJST))
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .overlay { message }
    }

    @ViewBuilder private var message: some View {
        if model.library.articles.isEmpty {
            NoContentView()
        } else if search.foundNothing(contentVersion: model.contentVersion) {
            ContentUnavailableView("見つかりませんでした", systemImage: "magnifyingglass")
        }
    }
}
