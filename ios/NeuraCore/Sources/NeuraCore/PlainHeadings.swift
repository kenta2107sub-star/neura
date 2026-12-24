import Foundation

/// 記号のない見出しを、Markdown の見出しに直す。
enum PlainHeadings {
    private static let headingLimit = 45
    /// 「はじめに」のような短い行は、題名ではなく見出し。
    private static let titleLengths = 9...100

    /// 元の題名の行を省き、記号のない見出しに `#` を付ける。番号とコードの中は変えない。
    /// `chapterLevel` は章にする見出しの段。
    static func normalized(_ source: String, chapterLevel: Int = 2) -> String {
        let lines = MarkdownParser.lines(of: source)
        var output = lines.map { $0.text(droppingIndentUpTo: 0) }
        let following = followingLines(lines)
        /// 直前の空行でない行。コードの中の行は入れない。
        var previous: Int?
        var fence: MarkdownParser.Line.Fence?
        /// 直前の番号付きの章に、元から付いている番号。
        var chapter: Int?
        for (index, line) in lines.enumerated() where !line.isBlank {
            if let opened = fence {
                if line.closes(opened) { fence = nil }
                continue
            }
            defer { previous = index }
            // 続きすぎた区切りの後からも、コードが始まる
            fence = (line.runawayParts?.last ?? line).openingFence
            guard fence == nil, let next = following[index] else { continue }
            if let heading = line.heading, heading.level <= chapterLevel {
                chapter = chapterNumber(of: heading.text) ?? chapter
            }
            let isAfterBlank = index == 0 || lines[index - 1].isBlank
            if previous == nil, next > index + 1, isTitle(line) {
                output[index] = ""
            } else if isHeading(line, next: lines[next], previous: previous.map { lines[$0] }) {
                let isSection = sectionTitle(of: line.content, chapter: chapter) != nil
                // 小数で始まる文は、見出しではない
                guard isSection || (isAfterBlank && numbering(of: line.content)?.isSection != true) else { continue }
                if !isSection { chapter = chapterNumber(of: line.content) ?? chapter }
                let level = min(isSection ? chapterLevel + 1 : chapterLevel, 6)
                // 見出しの終わりの「#」は記号とみなされるので、もう1つ付けて残す
                let end = line.content.hasSuffix("#") ? " #" : ""
                output[index] = String(repeating: "#", count: level) + " " + line.content + end
            }
        }
        return output.joined(separator: "\n")
    }

    /// 行ごとの、次の空行でない行の番号。
    private static func followingLines(_ lines: [MarkdownParser.Line]) -> [Int?] {
        var result: [Int?] = Array(repeating: nil, count: lines.count)
        var next: Int?
        for index in lines.indices.reversed() {
            result[index] = next
            if !lines[index].isBlank { next = index }
        }
        return result
    }

    /// 元の記事の題名とみなせる行か。
    private static func isTitle(_ line: MarkdownParser.Line) -> Bool {
        let text = line.content
        // 「。」が途中にある行は、題名ではなく文章
        return titleLengths.contains(text.count) && !text.contains("。") && !endsWith("、．.，,!！?？:：…・", text)
            && isPlain(line) && numbering(of: text) == nil
    }

    /// 前の空行のほかは、見出しの形に合う行か。
    private static func isHeading(
        _ line: MarkdownParser.Line, next: MarkdownParser.Line, previous: MarkdownParser.Line?
    ) -> Bool {
        let text = line.content
        guard line.indent == 0, text.count <= headingLimit, !endsWith("。、．.，,：:；;", text),
              !next.isSetextUnderline, !(line.hasPipe && next.isTableSeparator)
        else { return false }
        if numbering(of: text)?.isSection == false {
            return !isListItem(line, next: next, previous: previous)
        }
        let sentenceEnds = ["です", "ます", "でした", "ました", "ません", "だ", "！", "!", "…"]
        return isPlain(line) && !text.contains("。") && !sentenceEnds.contains(where: text.hasSuffix)
    }

    /// 番号の行が、番号付きのリストの項目か。項目の間に空行があるリストもある。
    private static func isListItem(
        _ line: MarkdownParser.Line, next: MarkdownParser.Line, previous: MarkdownParser.Line?
    ) -> Bool {
        // 字下げした次の行は、項目の続き
        if next.listItem?.number != nil || next.indent > 0 { return true }
        guard let number = line.listItem?.number, let before = previous?.listItem?.number else { return false }
        // 前の章がリストで終わることもあるので、番号が続くときだけ
        return before == number || before == number - 1
    }

    /// 記号で始まる部品、URL、記号だけの行ではないか。
    private static func isPlain(_ line: MarkdownParser.Line) -> Bool {
        let text = line.content
        return line.listItem == nil && line.heading == nil
            && !["*", "`", "|", ">", "![", "[![", "http://", "https://"].contains(where: text.hasPrefix)
            && text.contains { $0.isLetter || $0.isNumber }
    }

    private static func endsWith(_ marks: String, _ text: String) -> Bool {
        text.last.map(marks.contains) ?? false
    }

    /// 「4.1 構成」の番号が章の番号に続くときの、番号を除いた題名。「2.5 億円」のような数は番号とみなさない。
    static func sectionTitle(of text: String, chapter: Int?) -> String? {
        guard let numbering = numbering(of: text), numbering.isSection, numbering.number == chapter else { return nil }
        return numbering.title
    }

    /// 章の見出しに付いた番号。「4 考察」のように、点がないものも含める。
    static func chapterNumber(of text: String) -> Int? {
        if let numbering = numbering(of: text) { return numbering.isSection ? nil : numbering.number }
        let digits = text.prefix { $0.isASCII && $0.isNumber }
        guard digits.count <= 2, text.dropFirst(digits.count).first?.isWhitespace == true else { return nil }
        return Int(digits)
    }

    /// 「1. 課題」「4.1 構成」「4-1 構成」の、一番上の番号と、番号を除いた題名。
    static func numbering(of text: String) -> (number: Int, title: String, isSection: Bool)? {
        func digits(_ text: Substring) -> Substring { text.prefix { $0.isASCII && $0.isNumber } }
        let major = digits(text[...])
        let rest = text.dropFirst(major.count)
        guard major.count <= 2, let number = Int(major), let mark = rest.first, ".．-".contains(mark) else { return nil }
        var title = rest.dropFirst()
        let minor = digits(title)
        if !minor.isEmpty {
            title = title.dropFirst(minor.count)
            if title.first == "." { title = title.dropFirst() }
            guard mark != "．", minor.count <= 2, title.first?.isWhitespace == true else { return nil }
        } else if mark == "-" || (mark == "." && title.first.map { $0.isASCII && !$0.isWhitespace } ?? true) {
            // 「3.js」のような名前は番号ではない
            return nil
        }
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : (number, trimmed, !minor.isEmpty)
    }
}
