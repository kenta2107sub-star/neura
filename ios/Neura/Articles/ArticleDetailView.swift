import NeuraCore
import SwiftUI

/// 記事の画面。開くと既読になる。
@MainActor
struct ArticleDetailView: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model
    /// 区切り終わるまで `nil`。
    @State private var reading: Reading?
    /// `reading` の元の本文。
    @State private var readBody: String?
    @State private var marks = ReadingMarks()
    /// この記事に出る用語。
    @State private var terms: [Term] = []
    /// 本文の中で押した用語。
    @State private var peekedTerm: Term?
    /// 用語のシートを閉じた後に開く解説。
    @State private var nextTermID: String?
    @State private var openedTermID: String?

    private struct Content: Equatable {
        let body: String?
        let version: Int
    }

    var body: some View {
        ReadingView(reading: reading, marks: marks) {
            ArticleIntro(article: article)
        } footer: {
            ArticleFooter(terms: terms, url: article.article.url)
        }
        .environment(\.openURL, OpenURLAction { open($0) })
        .navigationTitle(article.article.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { FavoriteButton(articleID: article.id).tint(.white) }
        }
        .toolbarBackground(Palette.navy, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .whiteBackButton()
        .sheet(item: $peekedTerm, onDismiss: { openNextTerm() }) { term in
            TermPeekSheet(term: term) {
                nextTermID = term.id
                peekedTerm = nil
            }
        }
        .navigationDestination(item: $openedTermID) { TermDetailView(termID: $0).contentTint() }
        .onAppear { model.markRead(article.id) }
        .task(id: Content(body: article.article.body, version: model.contentVersion)) { await prepare() }
    }

    /// 本文の中のリンクを押したとき。
    private func open(_ url: URL) -> OpenURLAction.Result {
        if let termID = TermLink.termID(of: url) {
            peekedTerm = model.term(id: termID)
            return .handled
        }
        return url.isWeb ? .systemAction : .discarded
    }

    /// シートが閉じ終わる前に進むと、画面が開かないことがある。
    private func openNextTerm() {
        openedTermID = nextTermID
        nextTermID = nil
    }

    /// 本文が長いと時間がかかるので、画面の処理と分ける。
    private func prepare() async {
        let (content, matcher) = (article.article, model.matcher)
        let body = content.body ?? ""
        if readBody != body {
            let parsed = await Task.detached(priority: .userInitiated) { Reading(body: body) }.value
            guard !Task.isCancelled else { return }
            // 用語を調べ終わる前に、本文を出す
            (reading, readBody, marks) = (parsed, body, ReadingMarks())
        }
        guard let rows = reading?.rows else { return }
        let found = await Task.detached(priority: .userInitiated) {
            (marks: ReadingMarks(rows: rows, matcher: matcher), terms: matcher.terms(in: content))
        }.value
        guard !Task.isCancelled else { return }
        (marks, terms) = (found.marks, found.terms)
    }
}
