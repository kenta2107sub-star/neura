import Foundation
import NeuraCore
import SwiftUI

/// 太字、行内コード、リンクを含む、選択できる文章。ボタンの中では使わない。HTML は実行せず、文字として出す。
@MainActor
struct InlineText: View {
    let source: String
    var marks = TextMarks()

    var body: some View {
        Text(Self.attributed(source, marks: marks)).textSelection(.enabled)
    }

    /// `marks` の位置は、Markdown の記号を除いた文字で数える。
    nonisolated static func attributed(_ source: String, marks: TextMarks = TextMarks()) -> AttributedString {
        var text = parsed(source)
        let numbers = marks.numbers.compactMap { text.range(ofCharacters: $0) }.flatMap { range in
            text[range].runs.map { (range: $0.range, intent: $0.inlinePresentationIntent ?? []) }
        }
        let terms = marks.terms.compactMap { term in
            text.range(ofCharacters: term.range).map { (range: $0, link: TermLink.url(for: term.termID)) }
        }
        // 元からある斜体や取り消し線は残す
        for number in numbers {
            text[number.range].inlinePresentationIntent = number.intent.union(.stronglyEmphasized)
        }
        for term in terms {
            text[term.range].link = term.link
            text[term.range].underlineStyle = Text.LineStyle(pattern: .solid)
        }
        return text
    }

    /// Markdown の記号を除いた文字。
    nonisolated static func plain(_ source: String) -> String {
        String(parsed(source).characters)
    }

    /// 用語と数値を探すための文字。行内コードとリンクの中は、文字の数を変えずに、どの語とも一致しない文字にする。
    nonisolated static func searchable(_ source: String) -> String {
        let text = parsed(source)
        return text.runs.reduce(into: "") { result, run in
            let characters = text[run.range].characters
            let isCode = run.inlinePresentationIntent?.contains(.code) == true
            if isCode || run.link != nil {
                result += String(repeating: "\u{FFFC}", count: characters.count)
            } else {
                result += String(characters)
            }
        }
    }

    private nonisolated static func parsed(_ source: String) -> AttributedString {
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

private extension AttributedString {
    /// 文字の番号の範囲を、この文字列の位置にする。収まらなければ `nil`。
    func range(ofCharacters range: Range<Int>) -> Range<AttributedString.Index>? {
        guard let start = characters.index(startIndex, offsetBy: range.lowerBound, limitedBy: endIndex),
              let end = characters.index(start, offsetBy: range.count, limitedBy: endIndex)
        else { return nil }
        return start..<end
    }
}
