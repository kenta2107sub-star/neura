/// 章と短い段落に分けた本文。
public struct Reading: Equatable, Sendable {
    public let rows: [ReadingRow]
    /// 章が1つ以下なら空。
    public let chapterTitles: [String]

    public init(body: String) {
        // 改行が失われた本文の見出しは、解析しないと分からない
        let level = Self.chapterLevel(of: MarkdownParser.parse(body))
        let source = PlainHeadings.normalized(body, chapterLevel: level)
        let chapters = Self.chapters(of: MarkdownRow.rows(of: source), level: level)
        let isDivided = chapters.count > 1
        chapterTitles = isDivided ? chapters.map(\.title) : []

        var contents: [(chapter: Int?, content: ReadingRow.Content)] = []
        for (index, chapter) in chapters.enumerated() {
            if isDivided {
                contents.append((index + 1, .chapter(number: index + 1, title: chapter.title)))
            } else if !chapter.headings.isEmpty {
                contents.append((nil, .subheading(chapter.heading)))
            }
            contents += chapter.contents.map { (isDivided ? index + 1 : nil, $0) }
        }
        let lengths = contents.map(\.content.length)
        let total = Double(lengths.reduce(0, +))
        var read = 0
        rows = contents.enumerated().map { index, row in
            defer { read += lengths[index] }
            return ReadingRow(id: index, content: row.content, chapter: row.chapter, progress: Double(read) / total)
        }
    }

    /// 章にする見出しの段。一番上の段の見出しが1つだけなら、次の段も章にする。
    private static func chapterLevel(of blocks: [MarkdownBlock]) -> Int {
        let levels = blocks.compactMap { if case .heading(let level, _) = $0 { level } else { nil } }
        guard let top = levels.min() else { return 2 }
        let isOnlyOne = levels.filter { $0 == top }.count == 1
        return isOnlyOne ? levels.filter { $0 > top }.min() ?? top : top
    }

    private struct Chapter {
        /// つなげた章の題名の長さの上限。
        static let titleLimit = 120

        /// 中身のない章の見出しは、次の章の見出しとつなげる。最初の見出しより前では空。
        var headings: [String] = []
        var contents: [ReadingRow.Content] = []

        /// 章の帯を出さないときの見出し。
        var heading: String { headings.joined(separator: "：") }
        /// アプリが番号を付けるので、元の番号を外した題名。
        var title: String {
            headings.isEmpty ? "はじめに" : headings.map(Self.withoutNumber).joined(separator: "：")
        }
        /// 区切り線だけなら、中身がないとみなす。
        var isEmpty: Bool { contents.allSatisfy { $0 == .divider } }

        private static func withoutNumber(_ heading: String) -> String {
            guard let numbering = PlainHeadings.numbering(of: heading), !numbering.isSection else { return heading }
            return numbering.title
        }
    }

    private static func chapters(of rows: [MarkdownRow], level chapterLevel: Int) -> [Chapter] {
        var chapters: [Chapter] = []
        var current = Chapter()
        /// 直前の番号付きの章に、元から付いている番号。
        var number: Int?
        for row in rows {
            switch row.block {
            case .heading(let level, let heading) where level <= chapterLevel:
                let text = PlainHeadings.sectionTitle(of: heading, chapter: number) ?? heading
                number = PlainHeadings.chapterNumber(of: heading) ?? number
                if current.isEmpty, current.headings.isEmpty || current.heading.count + text.count < Chapter.titleLimit {
                    current = Chapter(headings: current.headings + [text])
                } else {
                    chapters.append(current)
                    current = Chapter(headings: [text])
                }
            case .heading(_, let text):
                // 「4.1 構成」の番号は、アプリが付ける章の番号とずれるので外す
                let title = PlainHeadings.sectionTitle(of: text, chapter: number) ?? text
                current.contents.append(.subheading(title))
            case .paragraph(let text):
                current.contents += SentenceSplitter.paragraphs(text).map(ReadingRow.Content.paragraph)
            case .list(let items):
                current.contents.append(.list(items.map { ReadingListItem($0) }))
            case .quote(let text):
                current.contents.append(.quote(text))
            case .code(let language, let text):
                current.contents.append(.code(language: language, text: text, copyText: row.copyText))
            case .table(let header, let rows):
                current.contents.append(.table(header: header, rows: rows))
            case .divider:
                current.contents.append(.divider)
            }
        }
        // 最後の見出しに中身がなければ、前の章の終わりに残す
        if current.isEmpty, !current.headings.isEmpty, !chapters.isEmpty {
            chapters[chapters.count - 1].contents.append(.subheading(current.heading))
        } else {
            chapters.append(current)
        }
        return chapters
    }
}
