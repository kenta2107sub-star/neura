import Foundation

/// 検索と照合に使う、記事の文字列。全角と半角をそろえた UTF-8 で持つ。
///
/// 全記事の本文は大きいため、`String` のまま調べず、一度だけ変換してバイト列を調べる。
struct SearchText: Sendable {
    /// 大文字と小文字を残したもの。
    let cased: [UInt8]
    /// 大文字と小文字もそろえたもの。
    let folded: [UInt8]

    init(_ article: Article) {
        // 改行でつなぎ、2つの項目にまたがる一致を防ぐ
        let text = ([article.title, article.summary] + article.keyPoints + [article.body ?? ""])
            .joined(separator: "\n")
        cased = Self.bytes(text, ignoringCase: false)
        folded = Self.bytes(text, ignoringCase: true)
    }

    static func bytes(_ text: String, ignoringCase: Bool) -> [UInt8] {
        let options: String.CompareOptions = ignoringCase ? [.widthInsensitive, .caseInsensitive] : .widthInsensitive
        return Array(text.folding(options: options, locale: nil).precomposedStringWithCanonicalMapping.utf8)
    }

    /// 検索欄の文字列を、空白で区切った語に分ける。
    static func words(in query: String) -> [[UInt8]] {
        query.split(whereSeparator: \.isWhitespace).map { bytes(String($0), ignoringCase: true) }
    }

    /// `needle` を含むか。`wholeWord` のときは、前後に英数字が続かない箇所だけを一致とする。
    static func contains(_ needle: [UInt8], in text: [UInt8], wholeWord: Bool = false) -> Bool {
        index(of: needle, in: text, wholeWord: wholeWord) != nil
    }

    /// `start` バイト目以降で、最初に一致する位置。`end` より後にはみ出す一致は含まない。
    /// 単語の区切りは、範囲の外の文字も見て調べる。
    static func index(
        of needle: [UInt8], in text: [UInt8], from start: Int = 0, to end: Int? = nil, wholeWord: Bool
    ) -> Int? {
        guard !needle.isEmpty, start < text.count else { return nil }
        let limit = end ?? text.count
        return text.withUnsafeBytes { text in
            needle.withUnsafeBytes { needle in
                guard let base = text.baseAddress, let target = needle.baseAddress else { return nil }
                var offset = start
                while offset < limit, let found = memmem(base + offset, limit - offset, target, needle.count) {
                    let index = base.distance(to: UnsafeRawPointer(found))
                    let next = index + needle.count
                    if !wholeWord
                        || (index == 0 || !isASCIIAlphanumeric(text[index - 1]))
                        && (next == text.count || !isASCIIAlphanumeric(text[next])) {
                        return index
                    }
                    offset = index + 1
                }
                return nil
            }
        }
    }

    private static func isASCIIAlphanumeric(_ byte: UInt8) -> Bool {
        let character = Character(Unicode.Scalar(byte))
        return character.isASCII && (character.isLetter || character.isNumber)
    }
}
