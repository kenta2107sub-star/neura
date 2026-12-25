import NeuraCore
import SwiftUI

/// 「用語」タブ。
@MainActor
struct TermListView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()
    @State private var text = ""

    var body: some View {
        NavigationStack(path: $screens.path) {
            // 用語は数百件なので、画面の処理の中で探す
            TermResultGrid(sections: model.glossary.sections(matching: text), isSearching: !text.isEmpty)
                .contentTint()
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("用語")
                .searchable(
                    text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "名前や説明を検索")
                .appDestinations()
        }
        // 用語の画面の分野の色の上では、戻るボタンの青い文字が読みにくい
        .tint(Palette.ink)
        .environment(screens)
    }
}

/// 分野ごとのカード。出すカードがなければ、その理由。
@MainActor
private struct TermResultGrid: View {
    let sections: [TermSection]
    let isSearching: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model.hasContent, model.updateFailureText != nil { UpdateFailureNotice() }
                if sections.isEmpty {
                    // 文も `ScrollView` の中に置き、文の上からも引き下げて更新できるようにする
                    TermListMessage().frame(maxWidth: .infinity, minHeight: 400)
                } else {
                    if !isSearching {
                        Text("集まったカード \(model.collectedCount)枚 / \(model.terms.count)枚")
                            .font(.subheadline)
                            .foregroundStyle(Palette.note)
                    }
                    grid
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 4, leading: 20, bottom: 24, trailing: 20))
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Palette.page)
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(sections) { section in
                Section {
                    ForEach(section.terms) { MiniTermCard(term: $0) }
                } header: {
                    Text(section.field)
                        .font(.title3)
                        .bold()
                        .foregroundStyle(FieldPalette(TermField(field: section.field)).title)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                }
            }
        }
    }

    /// 文字が大きいときは、用語名が読めるように列を減らす。
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : typeSize >= .xxLarge ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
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
