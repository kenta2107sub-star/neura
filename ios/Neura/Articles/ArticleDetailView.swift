import NeuraCore
import SwiftUI

/// 記事の画面。開くと既読になる。
@MainActor
struct ArticleDetailView: View {
    let article: LibraryArticle
    @Environment(AppModel.self) private var model
    @Environment(ScreenPath.self) private var screens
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

    private struct Content: Equatable {
        let body: String?
        let version: Int
    }

    var body: some View {
        GeometryReader { geometry in
            ReadingView(reading: reading, marks: marks) {
                ArticleIntro(article: article, topInset: geometry.safeAreaInsets.top)
            } footer: {
                ArticleFooter(terms: terms, url: article.article.url)
            }
        }
        .tint(CategoryTone(article.article.category).color)
        .environment(\.openURL, OpenURLAction { open($0) })
        // 次に開いた画面の、戻るボタンの名前になる
        .navigationTitle(article.article.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // 題名は絵の下に出すので、上のバーでは見せない
            ToolbarItem(placement: .principal) {
                Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) { FavoriteButton(articleID: article.id).tint(.white) }
        }
        .articleNight()
        .whiteBackButton()
        .sheet(item: $peekedTerm, onDismiss: { openNextTerm() }) { term in
            TermPeekSheet(term: term) {
                nextTermID = term.id
                peekedTerm = nil
            }
        }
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
        guard let termID = nextTermID else { return }
        nextTermID = nil
        screens.open(.term(termID))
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
