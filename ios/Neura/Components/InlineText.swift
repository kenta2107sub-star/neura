import NeuraCore
import SwiftUI

/// 太字、行内コード、リンクを含む、選択できる文章。ボタンの中では使わない。HTML は実行せず、文字として出す。
@MainActor
struct InlineText: View {
    let source: String

    var body: some View {
        Text(Self.attributed(source)).textSelection(.enabled)
    }

    static func attributed(_ source: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible)
        guard var text = try? AttributedString(markdown: source, options: options) else {
            return AttributedString(source)
        }
        // 開けないリンクは、ただの文字にする
        var blocked: [Range<AttributedString.Index>] = []
        for run in text.runs {
            if let link = run.link, !link.isWeb { blocked.append(run.range) }
        }
        for range in blocked { text[range].link = nil }
        return text
    }
}
