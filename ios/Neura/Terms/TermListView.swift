import NeuraCore
import SwiftUI

/// 「用語」タブ。
@MainActor
struct TermListView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""

    var body: some View {
        NavigationStack {
            // 用語は数百件なので、画面の処理の中で探す
            TermResultList(sections: model.glossary.sections(matching: text))
                .refreshable { await model.refresh(force: true) }
                .navigationTitle("用語")
                .searchable(
                    text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "名前や説明を検索")
                .appDestinations()
        }
    }
}

/// 分野ごとの一覧。
@MainActor
private struct TermResultList: View {
    let sections: [TermSection]
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.hasContent { UpdateFailureNotice() }
            ForEach(sections) { section in
                Section {
                    ForEach(section.terms) { TermRow(term: $0) }
                } header: {
                    Text(section.field)
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .overlay { message }
    }

    @ViewBuilder private var message: some View {
        if !model.hasContent {
            NoContentView()
        } else if model.terms.isEmpty, model.termsFailed {
            ContentUnavailableView(
                "用語を取得できませんでした。引き下げて更新してください", systemImage: "exclamationmark.triangle")
                // 文の上からでも、一覧を引き下げられるようにする
                .allowsHitTesting(false)
        } else if model.terms.isEmpty {
            ContentUnavailableView(
                "用語はまだありません", systemImage: "character.book.closed",
                description: Text("用語が公開されると、更新したときにここに出ます"))
        } else if sections.isEmpty {
            ContentUnavailableView("見つかりませんでした", systemImage: "magnifyingglass")
        }
    }
}
