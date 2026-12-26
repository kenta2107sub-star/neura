import NeuraCore
import SwiftUI

/// 解説の出典。URL は、読み込むときに `http` か `https` であることを確かめてある。
@MainActor
struct TermSourceSection: View {
    let sources: [TermSource]
    let open: (URL) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        if sources.isEmpty {
            AINote()
        } else {
            TermDetailSection("出典") {
                AINote()
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(sources.indices, id: \.self) { index in
                        let source = sources[index]
                        DividedRow {
                            TermWebLink(
                                title: source.title, url: source.url,
                                note: "確認日：\(source.retrievedAt.displayText(today: model.todayJST))", open: open)
                                .accessibilityIdentifier("source-\(index)")
                        }
                    }
                }
            }
        }
    }
}

/// 記事から加えた用語の、元の記事。アプリにない記事は Web で開く。
@MainActor
struct TermOriginSection: View {
    let url: URL
    let open: (URL) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        TermDetailSection("この用語を見つけた記事") {
            DividedRow {
                if let article = model.library.article(url: url) {
                    ArticleRow(article: article)
                } else {
                    TermWebLink(title: "元の記事を開く", url: url, note: nil, open: open)
                        .accessibilityIdentifier("open-source-article")
                }
            }
        }
    }
}

/// Web ページを開く行。題名の下に、ホスト名と補足を出す。
@MainActor
private struct TermWebLink: View {
    let title: String
    let url: URL
    let note: String?
    let open: (URL) -> Void

    var body: some View {
        Button { open(url) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold).foregroundStyle(Color("AccentColor"))
                Text([url.host(), note].compactMap { $0 }.joined(separator: "、"))
                    .font(.footnote)
                    .foregroundStyle(Palette.note)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}
