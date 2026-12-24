import Foundation

public struct MarkdownListItem: Equatable, Sendable {
    /// 入れ子の段。0 が一番外側。
    public let indent: Int
    /// 番号付きの項目に書かれた番号。記号の項目は nil。
    public let number: Int?
    public let text: String

    public init(indent: Int, number: Int?, text: String) {
        self.indent = indent
        self.number = number
        self.text = text
    }
}

/// 本文の表示用の部品。太字、行内コード、リンクは文字のまま残す。
public enum MarkdownBlock: Equatable, Sendable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case list(items: [MarkdownListItem])
    case quote(String)
    case code(language: String?, text: String)
    case table(header: [String], rows: [[String]])
    case divider
}

public enum MarkdownParser {
    /// これを超える段落は分ける（画面が固まらないようにする）。
    private static let paragraphLimit = 3000
    /// これを超える見出しの行は、改行が失われた本文とみなす。
    private static let headingLimit = 120
    /// 改行が失われた本文を分けるときの、段落の長さの目安。
    private static let repairedParagraphLength = 300
    /// これより列が多い表は、表にしない（行を列の数だけ埋めるため、重くなる）。
    private static let columnLimit = 30
    /// コードの開始行の、言語名などの長さの上限。
    private static let fenceInfoLimit = 40
    /// ASCII でない言語名などは、この長さまでの1語だけを認める。
    private static let fenceLabelLimit = 12
    /// 区切りの記号がこれより多く続く行は、止まらずに続いた区切りとみなす。
    private static let markLimit = 200

    public static func parse(_ source: String) -> [MarkdownBlock] {
        var lines = lines(of: source)
        var builder = Builder()
        var index = 0
        while index < lines.count {
            // コードの中の行は変えない。次の行は、表の区切りかを調べるので先に分ける
            if lines[index].openingFence == nil {
                for position in [index, index + 1] where position < lines.count {
                    guard let parts = lines[position].runawayParts else { continue }
                    lines.replaceSubrange(position...position, with: parts)
                }
            }
            let line = lines[index]
            if let fence = line.openingFence {
                builder.flush()
                var code: [String] = []
                index += 1
                // 閉じていなければ、最後までコード
                while index < lines.count, !lines[index].closes(fence) {
                    code.append(lines[index].text(droppingIndentUpTo: fence.indent))
                    index += 1
                }
                if index == lines.count, code.last == "" { code.removeLast() }
                let text = code.joined(separator: "\n")
                if !text.allSatisfy(\.isWhitespace) {
                    builder.blocks.append(.code(language: fence.language, text: text))
                } else if let info = fence.language, info.contains(where: \.isWhitespace) {
                    // 中身のないコードでも、開始行の2語以上の文字は残す
                    builder.blocks.append(.paragraph(info))
                }
            } else if line.isBlank {
                builder.blankLine()
            } else if line.isSetextUnderline, let title = builder.paragraph.popLast() {
                builder.flush()
                builder.heading(level: nil, text: title.trimmingCharacters(in: .whitespaces))
            } else if line.isDivider || line.isRunaway {
                builder.flush()
                builder.blocks.append(.divider)
            } else if let heading = line.heading {
                builder.flush()
                builder.heading(level: heading.level, text: heading.text)
            } else if let quoted = line.quoted {
                if builder.quote.isEmpty { builder.flush() }
                builder.quote.append(quoted)
            } else if let item = line.listItem {
                builder.listItem(item, indent: line.indent)
            } else if line.hasPipe, index + 1 < lines.count, lines[index + 1].isTableSeparator,
                      // 続きすぎた区切りで終わる表は、見出しの行を段落にする
                      !lines[index + 1].isRunaway || (index + 2 < lines.count && lines[index + 2].hasPipe) {
                let header = line.cells
                index += 2
                // 列の数が合わない表と、列が多すぎる表は、段落にする
                guard header.count == lines[index - 1].cells.count, header.count <= columnLimit else {
                    if builder.paragraph.isEmpty { builder.flush() }
                    builder.paragraph.append(line.trimmedEnd)
                    if lines[index - 1].isRunaway {
                        index -= 1
                    } else {
                        builder.paragraph.append(lines[index - 1].trimmedEnd)
                    }
                    continue
                }
                builder.flush()
                var rows: [[String]] = []
                while index < lines.count, lines[index].hasPipe, lines[index].runawayEnd == nil {
                    var cells = lines[index].cells
                    // 余った列は、文字を失わないように最後の列へつなげる
                    if cells.count > header.count {
                        cells[(header.count - 1)...] = [cells[(header.count - 1)...].joined(separator: " | ")]
                    }
                    // 足りない列の空欄は、画像を調べた後に足す（空欄を調べる分が重くなる）
                    var row = cells.map(removingImages)
                    row += Array(repeating: "", count: header.count - row.count)
                    rows.append(row)
                    index += 1
                }
                let titles = header.map(removingImages)
                if titles.contains(where: { !$0.isEmpty }) || rows.contains(where: { $0.contains { !$0.isEmpty } }) {
                    builder.blocks.append(.table(header: titles, rows: rows))
                }
                continue
            } else if !builder.items.isEmpty, !builder.afterBlank, line.indent > 0 {
                builder.items[builder.items.count - 1].lines.append(line.content)
            } else {
                if builder.paragraph.isEmpty { builder.flush() }
                builder.paragraph.append(line.trimmedEnd)
            }
            index += 1
        }
        builder.flush()
        return builder.blocks
    }

    static func lines(of source: String) -> [Line] {
        // 本文は約21万字になることがある。記号はすべて ASCII なので、バイトのまま調べる
        source.utf8.split(separator: 0x0A, omittingEmptySubsequences: false).map { bytes in
            Line(bytes.last == 0x0D ? Array(bytes.dropLast()) : Array(bytes))
        }
    }

    // MARK: - 組み立て

    /// 読んでいる途中の部品。段落、リスト、引用のうち、同時に持つのは1つだけ。
    private struct Builder {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var items: [(indent: Int, number: Int?, lines: [String])] = []
        /// リストの後に空行があった。次が項目なら、リストを続ける。
        var afterBlank = false
        /// 外側の段から順の字下げの幅。
        private var widths: [Int] = []

        mutating func blankLine() {
            if items.isEmpty { flush() } else { afterBlank = true }
        }

        /// `level` が nil なのは、`===` を下に置いた見出し。
        mutating func heading(level: Int?, text: String) {
            let text = removingImages(text)
            if text.isEmpty { return }
            if text.count <= headingLimit {
                blocks.append(.heading(level: level ?? 1, text: text))
            } else {
                blocks += repaired(text, level: level)
            }
        }

        mutating func listItem(_ item: (number: Int?, text: String), indent width: Int) {
            if items.isEmpty { flush() }
            afterBlank = false
            while let last = widths.last, width < last { widths.removeLast() }
            if width > widths.last ?? -1 { widths.append(width) }
            items.append((widths.count - 1, item.number, [item.text]))
        }

        mutating func flush() {
            if !paragraph.isEmpty {
                let text = removingImages(paragraph.joined(separator: "\n"))
                blocks += split(text).map(MarkdownBlock.paragraph)
            }
            if !quote.isEmpty {
                let text = removingImages(quote.joined(separator: "\n"))
                    .trimmingCharacters(in: .newlines)
                if !text.isEmpty { blocks.append(.quote(text)) }
            }
            let kept = items.compactMap { item -> MarkdownListItem? in
                let text = removingImages(item.lines.joined(separator: "\n"))
                return text.isEmpty ? nil : MarkdownListItem(indent: item.indent, number: item.number, text: text)
            }
            if !kept.isEmpty { blocks.append(.list(items: kept)) }
            paragraph = []
            quote = []
            items = []
            widths = []
            afterBlank = false
        }
    }

    // MARK: - 改行が失われた本文

    /// 見出しの行に本文全体が入ったものを、行内の `##`〜`######` の前で分ける。
    /// 見出しの終わりは分からないので、短い部分だけを見出しにして、残りは段落にする。
    private static func repaired(_ text: String, level: Int?) -> [MarkdownBlock] {
        let bytes = Array(text.utf8)
        let codeEnds = codeSpanEnds(in: bytes)
        var blocks: [MarkdownBlock] = []
        var level = level
        var start = 0
        var index = 0

        func emit(upTo end: Int) {
            let piece = String(decoding: bytes[start..<end], as: UTF8.self).trimmingCharacters(in: .whitespaces)
            if piece.isEmpty { return }
            if let level, piece.count <= headingLimit {
                blocks.append(.heading(level: level, text: piece))
            } else {
                blocks += sentenceGroups(piece).flatMap(split).map(MarkdownBlock.paragraph)
            }
        }

        while index < bytes.count {
            if bytes[index] == UInt8(ascii: "\\") {
                index += 2
            } else if let codeEnd = codeEnds[index] {
                index = codeEnd
            } else if bytes[index] == UInt8(ascii: "#") {
                var end = index
                while end < bytes.count, bytes[end] == UInt8(ascii: "#") { end += 1 }
                if (2...6).contains(end - index), end < bytes.count, bytes[end] == UInt8(ascii: " ") {
                    emit(upTo: index)
                    level = end - index
                    start = end
                }
                index = end
            } else {
                index += 1
            }
        }
        emit(upTo: bytes.count)
        return blocks
    }

    /// 文の区切りで、約300字ずつに分ける。行内コードの中では分けない。文字は失わない。
    private static func sentenceGroups(_ text: String) -> [String] {
        let bytes = Array(text.utf8)
        let codeEnds = codeSpanEnds(in: bytes)
        let ends = ["。", "！", "？", ". "].map { Array($0.utf8) }
        var parts: [String] = []
        var start = 0
        var count = 0
        var index = 0
        while index < bytes.count {
            let codeEnd = codeEnds[index]
            let end = codeEnd == nil ? ends.first { bytes[index...].starts(with: $0) } : nil
            let next = codeEnd ?? index + (end?.count ?? 1)
            // UTF-8 の続きのバイトは数えない
            count += bytes[index..<next].reduce(0) { $0 + ($1 & 0xC0 == 0x80 ? 0 : 1) }
            index = next
            if end != nil, count >= repairedParagraphLength {
                parts.append(String(decoding: bytes[start..<index], as: UTF8.self))
                start = index
                count = 0
            }
        }
        if start < bytes.count { parts.append(String(decoding: bytes[start...], as: UTF8.self)) }
        return parts
    }

    // MARK: - 長い段落

    /// 上限を超える段落を、文の区切り（なければ上限の位置）で分ける。文字は失わない。
    static func split(_ text: String) -> [String] {
        if text.isEmpty { return [] }
        if text.utf8.count <= paragraphLimit { return [text] }
        var parts: [String] = []
        var start = text.startIndex
        var count = 0
        var sentenceEnd: (index: String.Index, count: Int)?
        var previous: Character = " "
        var index = start
        while index < text.endIndex {
            let character = text[index]
            if count == paragraphLimit {
                let cut = sentenceEnd ?? (index, count)
                parts.append(String(text[start..<cut.index]))
                start = cut.index
                count -= cut.count
                sentenceEnd = nil
            }
            count += 1
            let next = text.index(after: index)
            let endsSentence = "。！？".contains(character)
                || (previous == "." && (character == " " || character == "\n"))
                // 区切りの直後の改行は、前の側に含める
                || (character == "\n" && sentenceEnd?.index == index)
            if endsSentence { sentenceEnd = (next, count) }
            previous = character
            index = next
        }
        parts.append(String(text[start...]))
        return parts
    }

    // MARK: - 画像

    /// 画像 `![alt](url)` と、画像だけのリンク `[![alt](img)](link)` を除く。行内コードの中は残す。
    private static func removingImages(_ text: String) -> String {
        guard text.utf8.contains(UInt8(ascii: "!")), text.contains("![") else { return text }
        let bytes = Array(text.utf8)
        let squares = closings(of: "[", "]", in: bytes)
        let rounds = closings(of: "(", ")", in: bytes)
        let codeEnds = codeSpanEnds(in: bytes)

        /// `start` から `[...](...)` があれば、その次の位置。
        func linkEnd(_ start: Int) -> Int? {
            guard start < bytes.count, let label = squares[start], label + 1 < bytes.count,
                  let url = rounds[label + 1]
            else { return nil }
            return url + 1
        }
        func imageEnd(_ start: Int) -> Int? {
            guard start + 1 < bytes.count, bytes[start] == UInt8(ascii: "!") else { return nil }
            return linkEnd(start + 1)
        }

        var kept: [UInt8] = []
        var removed = false
        // 画像を除いて空になった行は、行ごと除く
        var lineStart = 0
        var removedInLine = false
        func endLine() {
            guard removedInLine else { return }
            let line = String(decoding: kept[lineStart...], as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            kept.replaceSubrange(lineStart..., with: line.utf8)
            if line.isEmpty, lineStart > 0 { kept.removeLast() }
            removedInLine = false
        }

        var index = 0
        while index < bytes.count {
            var end = imageEnd(index)
            if end == nil, bytes[index] == UInt8(ascii: "["), let image = imageEnd(index + 1),
               image < bytes.count, bytes[image] == UInt8(ascii: "]"),
               image + 1 < bytes.count, let url = rounds[image + 1] {
                end = url + 1
            }
            if let end {
                removed = true
                removedInLine = true
                index = end
                continue
            }
            var next = index + 1
            if escapes(at: index, in: bytes) {
                next = index + 2
            } else if let codeEnd = codeEnds[index] {
                next = codeEnd
            }
            if bytes[index] == 0x0A {
                endLine()
                kept.append(0x0A)
                lineStart = kept.count
            } else {
                kept += bytes[index..<next]
            }
            index = next
        }
        guard removed else { return text }
        endLine()
        return String(decoding: kept, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    /// `\` が次の文字を打ち消すか。行末の `\` は、改行を打ち消さない。
    private static func escapes(at index: Int, in bytes: [UInt8]) -> Bool {
        bytes[index] == UInt8(ascii: "\\") && index + 1 < bytes.count && bytes[index + 1] != 0x0A
    }

    /// 開き括弧の位置から、対応する閉じ括弧の位置への表。
    private static func closings(of open: Unicode.Scalar, _ close: Unicode.Scalar, in bytes: [UInt8]) -> [Int: Int] {
        var result: [Int: Int] = [:]
        var stack: [Int] = []
        var lineEnd = -1
        var index = 0
        while index < bytes.count {
            if bytes[index] == 0x0A { lineEnd = index }
            if escapes(at: index, in: bytes) {
                index += 1
            } else if bytes[index] == UInt8(ascii: open) {
                stack.append(index)
            } else if bytes[index] == UInt8(ascii: close), let start = stack.popLast() {
                // `[...]` は、直後に `(` があるものだけがリンクや画像になる
                // `(...)` の URL は、行をまたがない
                if close == "]" ? index + 1 < bytes.count && bytes[index + 1] == UInt8(ascii: "(") : start > lineEnd {
                    result[start] = index
                }
            }
            index += 1
        }
        return result
    }

    /// 行内コードを始める `` ` `` の位置から、コードの次の位置への表。同じ数の `` ` `` で閉じる。
    static func codeSpanEnds(in bytes: [UInt8]) -> [Int: Int] {
        var runs: [Range<Int>] = []
        var index = 0
        while index < bytes.count {
            let start = index
            while index < bytes.count, bytes[index] == UInt8(ascii: "`") { index += 1 }
            if index > start { runs.append(start..<index) } else { index += 1 }
        }
        var result: [Int: Int] = [:]
        var nextEnd: [Int: Int] = [:]
        for run in runs.reversed() {
            // 閉じがない並びは、まとめて文字として扱う
            result[run.lowerBound] = nextEnd[run.count] ?? run.upperBound
            nextEnd[run.count] = run.upperBound
        }
        return result
    }

    // MARK: - 1行

    struct Line {
        typealias Fence = (marker: UInt8, length: Int, indent: Int, language: String?)

        private let bytes: [UInt8]
        /// 行頭の空白の幅（タブは4）。
        let indent: Int
        /// 行頭の空白を除いた最初の位置と、行末の空白を除いた終わりの位置。
        private let start: Int
        private let end: Int

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
            var start = 0
            var indent = 0
            while start < bytes.count, Self.isSpace(bytes[start]) {
                indent += bytes[start] == 0x09 ? 4 : 1
                start += 1
            }
            var end = bytes.count
            while end > start, Self.isSpace(bytes[end - 1]) { end -= 1 }
            self.start = start
            self.end = end
            self.indent = indent
        }

        private static func isSpace(_ byte: UInt8) -> Bool { byte == 0x20 || byte == 0x09 }

        var isBlank: Bool { start == end }
        var content: String { string(start, end) }
        var trimmedEnd: String { string(0, end) }

        private func string(_ from: Int, _ to: Int) -> String {
            String(decoding: bytes[from..<to], as: UTF8.self)
        }

        func text(droppingIndentUpTo limit: Int) -> String {
            var from = 0
            var width = 0
            while from < start, width < limit {
                width += bytes[from] == 0x09 ? 4 : 1
                from += 1
            }
            return string(from, bytes.count)
        }

        /// `position` から `character` が続く数。
        private func run(of character: UInt8, at position: Int) -> Int {
            var index = position
            while index < end, bytes[index] == character { index += 1 }
            return index - position
        }

        /// 区切りの記号と空白だけが行頭から続き、記号が `markLimit` より多いとき、その次の位置。
        var runawayEnd: Int? {
            var index = start
            var marks = 0
            while index < end, Self.isSpace(bytes[index]) || "-|:=".utf8.contains(bytes[index]) {
                if !Self.isSpace(bytes[index]) { marks += 1 }
                index += 1
            }
            return marks > markLimit ? index : nil
        }

        var isRunaway: Bool { runawayEnd == end }

        /// 続きすぎた区切りの後に文字があるとき、区切りと、残りの文字の2行。
        var runawayParts: [Line]? {
            guard let runawayEnd, runawayEnd < end else { return nil }
            return [Line(Array(bytes[..<runawayEnd])), Line(Array(bytes[runawayEnd...]))]
        }

        private func skippingSpaces(_ position: Int) -> Int {
            var index = position
            while index < end, Self.isSpace(bytes[index]) { index += 1 }
            return index
        }

        /// 短い ASCII の並びか、ごく短い1語。`` ` `` と文の区切りの記号があるものは認めない。
        /// 1語のときは、認める記号も限る（`Note:` のような文章を残す）。
        /// `main.py` のような、後に空白のない `.` は区切りではない。
        private static func isInfoString(_ info: String) -> Bool {
            let characters = Array(info)
            guard characters.count <= fenceInfoLimit else { return false }
            let isWord = characters.count <= fenceLabelLimit && !info.contains(where: \.isWhitespace)
            if !info.allSatisfy(\.isASCII) {
                // ASCII でないものは、記号のない1語だけ
                return isWord && !info.contains(where: \.isPunctuation)
            }
            if !info.isEmpty, !info.contains(where: \.isWhitespace) { return isASCIIWord(info) }
            return characters.indices.allSatisfy { index in
                switch characters[index] {
                case "`", "!", "?": false
                case ".", ",": index + 1 < characters.count && !characters[index + 1].isWhitespace
                default: true
                }
            }
        }

        /// `objective-c` のような言語名か、`python:src/main.py` のような言語名とファイル名。
        private static func isASCIIWord(_ word: String) -> Bool {
            func isName(_ text: Substring, _ marks: String) -> Bool {
                !text.isEmpty && text.allSatisfy { $0.isLetter || $0.isNumber || marks.contains($0) }
            }
            let parts = word.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            return !word.hasSuffix(".") && isName(parts[0], "+#-._")
                && (parts.count == 1 || isName(parts[1], "+#-._/"))
        }

        var openingFence: Fence? {
            guard start < end, bytes[start] == UInt8(ascii: "`") || bytes[start] == UInt8(ascii: "~") else { return nil }
            let marker = bytes[start]
            let length = run(of: marker, at: start)
            guard length >= 3 else { return nil }
            let language = string(skippingSpaces(start + length), end)
            // 文章が続く行は、本文として残す
            guard Self.isInfoString(language) else { return nil }
            return (marker, length, indent, language.isEmpty ? nil : language)
        }

        func closes(_ fence: Fence) -> Bool {
            let length = run(of: fence.marker, at: start)
            return length >= fence.length && start + length == end
        }

        var isSetextUnderline: Bool {
            end - start >= 3 && run(of: UInt8(ascii: "="), at: start) == end - start
        }

        /// `---` `***` `___`。間の空白は許す。
        var isDivider: Bool {
            guard start < end, "-*_".utf8.contains(bytes[start]) else { return false }
            var count = 0
            for byte in bytes[start..<end] where !Self.isSpace(byte) {
                guard byte == bytes[start] else { return false }
                count += 1
            }
            return count >= 3
        }

        var heading: (level: Int, text: String)? {
            let level = run(of: UInt8(ascii: "#"), at: start)
            guard indent <= 3, (1...6).contains(level) else { return nil }
            let from = skippingSpaces(start + level)
            // 末尾の `#` は、空白の後にあるものだけを除く
            var to = end
            while to > from, bytes[to - 1] == UInt8(ascii: "#") { to -= 1 }
            if to > from, !Self.isSpace(bytes[to - 1]) { to = end }
            while to > from, Self.isSpace(bytes[to - 1]) { to -= 1 }
            return (level, string(from, to))
        }

        var quoted: String? {
            guard start < end, bytes[start] == UInt8(ascii: ">") else { return nil }
            let from = start + 1 < end && Self.isSpace(bytes[start + 1]) ? start + 2 : start + 1
            return string(from, end)
        }

        var listItem: (number: Int?, text: String)? {
            var index = start
            while index < end, index - start < 9, (0x30...0x39).contains(bytes[index]) { index += 1 }
            let ordered = index > start
            let markers = ordered ? ".)" : "-*+"
            guard index + 1 < end, markers.utf8.contains(bytes[index]), Self.isSpace(bytes[index + 1]) else { return nil }
            return (ordered ? Int(string(start, index)) : nil, string(skippingSpaces(index + 1), end))
        }

        var hasPipe: Bool {
            var index = start
            while index < end {
                if bytes[index] == UInt8(ascii: "|") { return true }
                index += bytes[index] == UInt8(ascii: "\\") ? 2 : 1
            }
            return false
        }

        /// `|` で区切った中身。`\|` は区切らず `|` にする。
        var cells: [String] {
            var cells: [[UInt8]] = [[]]
            var index = start
            while index < end {
                if bytes[index] == UInt8(ascii: "\\"), index + 1 < end {
                    if bytes[index + 1] != UInt8(ascii: "|") { cells[cells.count - 1].append(bytes[index]) }
                    cells[cells.count - 1].append(bytes[index + 1])
                    index += 2
                    continue
                }
                if bytes[index] == UInt8(ascii: "|") {
                    cells.append([])
                } else {
                    cells[cells.count - 1].append(bytes[index])
                }
                index += 1
            }
            var result = cells.map { String(decoding: $0, as: UTF8.self).trimmingCharacters(in: .whitespaces) }
            // 両端の `|` の外側は、列ではない
            if result.count > 1, result.first == "" { result.removeFirst() }
            if result.count > 1, result.last == "" { result.removeLast() }
            return result
        }

        var isTableSeparator: Bool {
            guard hasPipe else { return false }
            return cells.allSatisfy { cell in
                var dashes = Substring(cell)
                if dashes.first == ":" { dashes.removeFirst() }
                if dashes.last == ":" { dashes.removeLast() }
                return !dashes.isEmpty && dashes.utf8.allSatisfy { $0 == UInt8(ascii: "-") }
            }
        }
    }
}
