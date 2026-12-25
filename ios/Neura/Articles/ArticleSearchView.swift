import NeuraCore
import SwiftUI

/// 記事の検索と絞り込み。
@MainActor
struct ArticleSearchView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var filter = ArticleFilter.all
    @State private var search = ArticleSearch()

    var body: some View {
        ArticleResultList(search: search)
            .navigationTitle("記事を検索")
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
            .contentTint()
            .articleNight(showsBar: true)
            .whiteBackButton()
    }

    private var query: ArticleQuery {
        ArticleQuery(
            text: text, filter: filter, favorites: model.favorites, contentVersion: model.contentVersion)
    }
}

/// 配信日ごとの結果。
@MainActor
private struct ArticleResultList: View {
    let search: ArticleSearch
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                ForEach(search.sections ?? []) { section in
                    Section {
                        ForEach(section.articles) { article in
                            StoryRow(article: article).padding(.horizontal, 20).padding(.vertical, 11)
                        }
                    } header: {
                        ArticleDayHeader(day: section.day.displayText(today: model.todayJST))
                    }
                }
            }
            .padding(.bottom, 24)
        }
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

/// 配信日。動かしている間は上に残るので、下の行が透けないように地を付ける。
@MainActor
private struct ArticleDayHeader: View {
    let day: String

    var body: some View {
        Text(day)
            .font(.headline)
            .foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(EdgeInsets(top: 14, leading: 20, bottom: 6, trailing: 20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.night)
    }
}
