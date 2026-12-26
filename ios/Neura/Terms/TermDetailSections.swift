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

/// 使われる場面。
@MainActor
struct TermUseCases: View {
    let term: Term

    var body: some View {
        if !term.useCases.isEmpty {
            TermDetailSection("使われる場面") {
                ForEach(term.useCases.indices, id: \.self) { index in
                    let text = term.useCases[index]
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: UseCaseSymbol.name(for: text))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(FieldPalette(TermField(field: term.field)).title)
                            .frame(width: 30)
                            .accessibilityHidden(true)
                        Text(text).font(.callout).textSelection(.enabled)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        FieldPalette(TermField(field: term.field)).tint, in: RoundedRectangle(cornerRadius: 16))
                }
                Text("AIが考えた例").font(.caption).foregroundStyle(Palette.note)
            }
        }
    }
}

/// 使われる場面の文に添える記号。文に出る言葉で決める。先にあるものを優先する。
enum UseCaseSymbol {
    private static let symbols: [(words: [String], symbol: String)] = [
        (["医療", "医薬品", "患者", "バイオ"], "cross.case"),
        (["問い合わせ", "カスタマー", "コールセンター", "チャットボット", "ヘルプ"], "headphones"),
        (["自動運転", "ロボタクシー", "ドローン"], "car"),
        (["会議", "議事録"], "person.3"),
        (["ECサイト", "電子商取引", "商品", "売上"], "cart"),
        (["金融", "投資"], "yensign.circle"),
        (["翻訳"], "globe"),
        (["材料", "実験", "触媒"], "flask"),
        (["工場", "製造", "プラント", "生産", "設備"], "gearshape.2"),
        (["ロボット"], "gearshape"),
        (["検索", "レコメンド"], "magnifyingglass"),
        (["画像", "写真"], "photo"),
        (["マニュアル", "文書", "ドキュメント", "論文"], "doc.text"),
        (["開発", "コード", "プログラミング", "API"], "chevron.left.forwardslash.chevron.right"),
        (["データ"], "chart.bar"),
        (["研究", "大学"], "building.columns"),
    ]

    static func name(for text: String) -> String {
        symbols.first { $0.words.contains { text.contains($0) } }?.symbol ?? "briefcase"
    }
}

/// たたんだ解説と、いつも見える表。
@MainActor
struct TermExplanation: View {
    let term: Term

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ReadMore("くわしく読む") {
                VStack(alignment: .leading, spacing: 12) {
                    Text(term.short).bold().lineSpacing(6)
                    Text(term.detail).lineSpacing(8)
                }
                .textSelection(.enabled)
            }
            if let table = term.table {
                TermTableView(table: table)
                    // 右に続きがあることが分かるように、画面の端まで出す
                    .padding(.trailing, -20)
            }
        }
        .padding(.top, 8)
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
                    DividedArticleRows(articles: articles)
                } else {
                    Text("記事を調べています").foregroundStyle(Palette.note)
                }
            }
        }
    }
}
