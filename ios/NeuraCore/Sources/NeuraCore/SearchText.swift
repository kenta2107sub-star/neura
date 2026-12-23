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
        guard !needle.isEmpty else { return false }
        return text.withUnsafeBytes { text in
            needle.withUnsafeBytes { needle in
                guard let start = text.baseAddress, let target = needle.baseAddress else { return false }
                var offset = 0
                while let found = memmem(start + offset, text.count - offset, target, needle.count) {
                    let index = start.distance(to: UnsafeRawPointer(found))
                    let end = index + needle.count
                    if !wholeWord
                        || (index == 0 || !isASCIIAlphanumeric(text[index - 1]))
                        && (end == text.count || !isASCIIAlphanumeric(text[end])) {
                        return true
                    }
                    offset = index + 1
                }
                return false
            }
        }
    }

    private static func isASCIIAlphanumeric(_ byte: UInt8) -> Bool {
        let character = Character(Unicode.Scalar(byte))
        return character.isASCII && (character.isLetter || character.isNumber)
    }
}
