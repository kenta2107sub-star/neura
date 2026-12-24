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
        for (index, line) in lines.enumerated() where !line.isBlank {
            if let opened = fence {
                if line.closes(opened) { fence = nil }
                continue
            }
            defer { previous = index }
            // 続きすぎた区切りの後からも、コードが始まる
            fence = (line.runawayParts?.last ?? line).openingFence
            guard fence == nil, let next = following[index] else { continue }
            let isAfterBlank = index == 0 || lines[index - 1].isBlank
            if previous == nil, next > index + 1, isTitle(line) {
                output[index] = ""
            } else if isHeading(line, next: lines[next], previous: previous.map { lines[$0] }) {
                let isSub = numbering(of: line.content)?.isSub ?? false
                guard isAfterBlank || isSub else { continue }
                let level = min(isSub ? chapterLevel + 1 : chapterLevel, 6)
                output[index] = String(repeating: "#", count: level) + " " + line.content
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
        return titleLengths.contains(text.count) && !text.contains("。") && !endsWith("、．.，,!！:：…・", text)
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
        if let numbering = numbering(of: text) {
            return numbering.isSub || !isListItem(line, next: next, previous: previous)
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

    /// 「1. 課題」「4.1 構成」「4-1 構成」の、番号を除いた題名。
    static func numbering(of text: String) -> (title: String, isSub: Bool)? {
        func digits(_ text: Substring) -> Substring { text.prefix { $0.isASCII && $0.isNumber } }
        let major = digits(text[...])
        let rest = text.dropFirst(major.count)
        guard (1...2).contains(major.count), let mark = rest.first, ".．-".contains(mark) else { return nil }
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
        return trimmed.isEmpty ? nil : (trimmed, !minor.isEmpty)
    }
}
