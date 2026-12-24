import NeuraCore
import SwiftUI

/// 解説の出典。URL は、読み込むときに `http` か `https` であることを確かめてある。
@MainActor
struct TermSourceSection: View {
    let sources: [TermSource]
    let open: (URL) -> Void

    var body: some View {
        if !sources.isEmpty {
            Section {
                ForEach(sources.indices, id: \.self) { index in
                    TermSourceRow(source: sources[index], open: open)
                        .accessibilityIdentifier("source-\(index)")
                }
            } header: {
                TermSectionHeader("出典")
            }
        }
    }
}

@MainActor
private struct TermSourceRow: View {
    let source: TermSource
    let open: (URL) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Button { open(source.url) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                Group {
                    Text(source.url.host() ?? "")
                    Text("確認日：\(source.retrievedAt.displayText(today: model.todayJST))")
                }
                .font(.caption)
                .foregroundStyle(Color.secondary)
            }
            .multilineTextAlignment(.leading)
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
        Section {
            if let article = model.library.article(url: url) {
                ArticleRow(article: article)
            } else {
                Button { open(url) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("元の記事を開く")
                        Text(url.host() ?? "").font(.caption).foregroundStyle(Color.secondary)
                    }
                }
                .accessibilityIdentifier("open-source-article")
            }
        } header: {
            TermSectionHeader("この用語を見つけた記事")
        }
    }
}
