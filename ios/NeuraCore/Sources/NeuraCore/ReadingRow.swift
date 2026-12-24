import Foundation

public struct ReadingListItem: Equatable, Sendable {
    /// 入れ子の段。0 が一番外側。
    public let indent: Int
    public let number: Int?
    /// 項目の見出し。文が続かない「太字の部分」か「短い文。＋空白＋説明」で始まる項目だけが持つ。
    public let title: String?
    /// 見出しを除いた文字。項目が見出しだけなら空。
    public let text: String

    public init(indent: Int, number: Int?, title: String?, text: String) {
        self.indent = indent
        self.number = number
        self.title = title
        self.text = text
    }

    init(_ item: MarkdownListItem) {
        let parts = Self.boldTitle(item.text) ?? Self.sentenceTitle(item.text)
        self.init(indent: item.indent, number: item.number, title: parts?.title, text: parts?.text ?? item.text)
    }

    private static func boldTitle(_ text: String) -> (title: String, text: String)? {
        guard text.hasPrefix("**"), let end = text.dropFirst(2).range(of: "**") else { return nil }
        let bold = text[text.index(text.startIndex, offsetBy: 2)..<end.lowerBound]
        guard (2...60).contains(bold.count) else { return nil }
        var title = bold[...]
        while let last = title.last, last.isWhitespace || "。.：:".contains(last) { title.removeLast() }
        guard !title.isEmpty, let rest = explanation(after: bold, text[end.upperBound...]) else { return nil }
        return (title.trimmingCharacters(in: .whitespaces), rest)
    }

    /// 太字の後の説明。間の記号は、分けて表示すると要らないので除く。太字から文が続くなら nil。
    private static func explanation(after bold: Substring, _ text: Substring) -> String? {
        var rest = text
        if let first = rest.first, "：:。.".contains(first) {
            rest = rest.dropFirst()
            // 「**GPT-5**.6」のような名前の途中では分けない
            if first == ".", rest.first?.isWhitespace == false { return nil }
            return rest.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let first = rest.first, !first.isWhitespace, bold.last != "。" { return nil }
        let explanation = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        // 「**名前** は…」の助詞の前で分けると、文が切れる。太字だけで文が終わっていれば、助詞ではない
        let particles = ["は", "が", "を", "に", "で", "と", "も", "へ", "の", "や", "から", "より", "まで"]
        let isSentence = bold.last.map("。.：:？！?!".contains) ?? false
        return !isSentence && particles.contains(where: explanation.hasPrefix) ? nil : explanation
    }

    /// かっこ、行内コード、太字の外にある最初の「。」の後が空白なら、そこまでを見出しにする。
    private static func sentenceTitle(_ text: String) -> (title: String, text: String)? {
        let sentences = SentenceSplitter.sentences(text)
        guard let index = sentences.firstIndex(where: { $0.last == "。" }) else { return nil }
        let title = sentences[...index].joined().dropLast()
        let rest = String(sentences[(index + 1)...].joined())
        guard (3...44).contains(title.count), !title.contains("。"), rest.first?.isWhitespace == true else { return nil }
        let trimmed = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : (String(title), trimmed)
    }
}

/// 記事を読む画面の1行。太字、行内コード、リンクは、Markdown の文字のまま残す。
public struct ReadingRow: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case chapter(number: Int, title: String)
        case subheading(String)
        case paragraph(String)
        case list([ReadingListItem])
        case quote(String)
        case code(language: String?, text: String, copyText: String?)
        case table(header: [String], rows: [[String]])
        case divider
    }

    /// 上からの順番。
    public let id: Int
    public let content: Content
    /// 1から始まる章の番号。章が1つ以下の本文では nil。
    public let chapter: Int?
    /// この行の始まりまでに読んだ割合。0…1。文字数で数える。
    public let progress: Double
}

extension ReadingRow.Content {
    /// 進み具合の計算に使う文字数。どの行でも進むように、1以上にする。
    var length: Int {
        let count = switch self {
        case .chapter(_, let text), .subheading(let text), .paragraph(let text), .quote(let text),
             .code(_, let text, _):
            text.count
        case .list(let items):
            items.reduce(0) { $0 + ($1.title?.count ?? 0) + $1.text.count }
        case .table(let header, let rows):
            ([header] + rows).reduce(0) { $0 + $1.reduce(0) { $0 + $1.count } }
        case .divider:
            1
        }
        return max(count, 1)
    }
}
