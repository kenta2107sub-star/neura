import NeuraCore
import SwiftUI

/// 「記事」タブ。
@MainActor
struct ArticleListView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var filter = ArticleFilter.all
    @State private var search = ArticleSearch()

    var body: some View {
        NavigationStack {
            ArticleResultList(search: search)
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("記事")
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
        // 用語の画面の分野の色の上では、戻るボタンの青い文字が読みにくい
        .tint(Palette.ink)
    }

    private var query: ArticleQuery {
        ArticleQuery(
            text: text, filter: filter, favorites: model.favorites, contentVersion: model.contentVersion)
    }
}

/// 配信日ごとの一覧。
@MainActor
private struct ArticleResultList: View {
    let search: ArticleSearch
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if !model.library.articles.isEmpty { UpdateFailureNotice() }
            ForEach(search.sections ?? []) { section in
                Section {
                    ForEach(section.articles) { article in
                        ArticleRow(article: article)
                            .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 12))
                    }
                    .listRowBackground(Palette.page)
                } header: {
                    Text(section.day.displayText(today: model.todayJST))
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                        .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 8, trailing: 20))
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Palette.page)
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
