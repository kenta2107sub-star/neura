import NeuraCore
import SwiftUI

/// 用語の画面の1区切り。見出しと、その中身。
@MainActor
struct TermDetailSection<Content: View>: View {
    private let title: String
    private let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title)
            content
        }
    }
}

/// 上に線を引いた1行。記事と出典の並びに使う。
@MainActor
struct TermDetailRow<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Palette.separator).frame(height: 0.5)
            // 押せる文字の色と中央寄せになるのを防ぐ
            content.buttonStyle(.plain).multilineTextAlignment(.leading)
        }
        .padding(.bottom, 2)
    }
}

/// 説明、表、使われる場面。
@MainActor
struct TermExplanation: View {
    let term: Term

    var body: some View {
        TermDetailSection("一言で") {
            Text(term.short).font(.title3).bold().lineSpacing(6).textSelection(.enabled)
            AINote()
        }
        TermDetailSection("もう少し詳しく") {
            Text(term.detail).lineSpacing(8).textSelection(.enabled)
            if let table = term.table {
                TermTableView(table: table)
                    // 右に続きがあることが分かるように、画面の端まで出す
                    .padding(.trailing, -20)
                    .padding(.top, 8)
            }
        }
        if !term.useCases.isEmpty {
            TermDetailSection("使われる場面") {
                Text("AIが考えた例").font(.caption).foregroundStyle(Palette.note)
                ForEach(term.useCases.indices, id: \.self) { index in
                    Text(term.useCases[index])
                        .textSelection(.enabled)
                        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            FieldPalette(TermField(field: term.field)).tint, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }
}

@MainActor
struct TermRelatedSection: View {
    let terms: [Term]

    var body: some View {
        if !terms.isEmpty {
            TermDetailSection("関連する用語") { MiniTermCardRow(terms: terms) }
        }
    }
}

@MainActor
struct TermArticleSection: View {
    /// 調べ終わるまで `nil`。
    let articles: [LibraryArticle]?

    var body: some View {
        if articles?.isEmpty != true {
            TermDetailSection("この用語が出た記事") {
                if let articles {
                    ForEach(articles) { article in
                        TermDetailRow { ArticleRow(article: article) }
                    }
                } else {
                    Text("記事を調べています").foregroundStyle(Palette.note)
                }
            }
        }
    }
}
