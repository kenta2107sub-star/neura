import NeuraCore
import SwiftUI

/// 「用語」タブだけから開く画面。
enum TermsRoute: Hashable {
    case search
}

/// 「用語」タブ。
@MainActor
struct TermListView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()

    var body: some View {
        NavigationStack(path: $screens.path) {
            TermShelf()
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("用語")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink(value: TermsRoute.search) {
                            Label("用語を検索", systemImage: "magnifyingglass").fontWeight(.semibold)
                        }
                        .accessibilityIdentifier("term-search")
                    }
                }
                .appDestinations()
                .navigationDestination(for: TermsRoute.self) { route in
                    switch route {
                    case .search: TermSearchView().contentTint()
                    }
                }
        }
        .tint(screens.backTint)
        .environment(screens)
    }
}

/// 集めた数、分野の輪、分野ごとのカード。
@MainActor
private struct TermShelf: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let sections = model.glossary.sections(matching: "")
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if model.hasContent, model.updateFailureText != nil { UpdateFailureNotice() }
                    if sections.isEmpty {
                        // 文も `ScrollView` の中に置き、文の上からも引き下げて更新できるようにする
                        TermListMessage().frame(maxWidth: .infinity, minHeight: 400)
                    } else {
                        CollectedCount()
                        FieldRings { field in
                            guard let section = sections.first(where: { TermField(field: $0.field) == field })
                            else { return }
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                                scroll.scrollTo(section.id, anchor: .top)
                            }
                        }
                        TermGrid(sections: sections)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
            }
            .background(Palette.page)
        }
    }
}

@MainActor
private struct CollectedCount: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "rectangle.stack.fill").foregroundStyle(Palette.tab)
            Text("\(model.collectedCount)").font(.title.weight(.black)).foregroundStyle(Palette.ink)
            Text("/ \(model.terms.count)").font(.headline).foregroundStyle(Palette.note)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("集まったカード \(model.collectedCount)枚 / \(model.terms.count)枚")
        .accessibilityIdentifier("collected-count")
    }
}

/// 用語の検索。名前、別名、説明を調べる。
@MainActor
struct TermSearchView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""

    var body: some View {
        // 用語は数百件なので、画面の処理の中で探す
        let sections = model.glossary.sections(matching: text)
        ScrollView {
            Group {
                if sections.isEmpty {
                    TermListMessage().frame(maxWidth: .infinity, minHeight: 400)
                } else {
                    TermGrid(sections: sections)
                }
            }
            .padding(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Palette.page)
        .navigationTitle("用語を検索")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "名前や説明を検索")
    }
}

/// 分野ごとのカード。分野の `id` へ移れるように、分野はまとめて作り、カードは見える所だけを作る。
@MainActor
private struct TermGrid: View {
    let sections: [TermSection]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    Text(section.field)
                        .font(.title3)
                        .bold()
                        .foregroundStyle(FieldPalette(TermField(field: section.field)).title)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(section.terms) { MiniTermCard(term: $0) }
                    }
                }
                .id(section.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 文字が大きいときは、用語名が読めるように列を減らす。
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : typeSize >= .xxLarge ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: count)
    }
}

/// カードが1枚もない理由。
@MainActor
private struct TermListMessage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if !model.hasContent {
            NoContentView()
        } else if model.terms.isEmpty, model.termsFailed {
            ContentUnavailableView(
                "用語を取得できませんでした。引き下げて更新してください", systemImage: "exclamationmark.triangle")
        } else if model.terms.isEmpty {
            ContentUnavailableView(
                "用語はまだありません", systemImage: "character.book.closed",
                description: Text("用語が公開されると、更新したときにここに出ます"))
        } else {
            ContentUnavailableView("見つかりませんでした", systemImage: "magnifyingglass")
        }
    }
}
