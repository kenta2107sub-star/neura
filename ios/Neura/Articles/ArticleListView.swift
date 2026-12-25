import NeuraCore
import SwiftUI

/// 「記事」タブ。
@MainActor
struct ArticleListView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()
    @State private var text = ""
    @State private var filter = ArticleFilter.all
    @State private var search = ArticleSearch()

    var body: some View {
        NavigationStack(path: $screens.path) {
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
        .environment(screens)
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
        // `List` では、リンクの行に消せない矢印が付く
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                if !model.library.articles.isEmpty {
                    UpdateFailureNotice().padding(EdgeInsets(top: 12, leading: 20, bottom: 0, trailing: 20))
                }
                ForEach(search.sections ?? []) { section in
                    Section {
                        ForEach(section.articles) { article in
                            DividedRow { ArticleRow(article: article).padding(.vertical, 4) }
                                .padding(.horizontal, 20)
                        }
                    } header: {
                        ArticleDayHeader(day: section.day.displayText(today: model.todayJST))
                    }
                }
            }
            .padding(.bottom, 24)
        }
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

/// 配信日。動かしている間は上に残るので、下の行が透けないように地を付ける。
@MainActor
private struct ArticleDayHeader: View {
    let day: String

    var body: some View {
        Text(day)
            .font(.headline)
            .foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(EdgeInsets(top: 16, leading: 20, bottom: 10, trailing: 20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.page)
    }
}
