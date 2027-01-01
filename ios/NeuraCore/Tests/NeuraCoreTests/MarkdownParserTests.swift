import Foundation
import NeuraCore
import Testing

private func parse(_ source: String) -> [MarkdownBlock] {
    MarkdownParser.parse(source)
}

private func item(_ text: String, _ indent: Int = 0, number: Int? = nil) -> MarkdownListItem {
    MarkdownListItem(indent: indent, number: number, text: text)
}

@Test func parsesEachBlock() {
    let source = """
        # 見出し

        **太字**と`code`と[リンク](https://example.com)の段落。
        2行目。

        - 一
          - 一の中
        - 二

        1. 最初
        2. 次

        > 引用1
        > 引用2

        ```swift
        let a = 1

        # コメント
        ```

        | 名前 | 値 |
        |:---|---:|
        | a | 1 |

        ---
        """
    #expect(parse(source) == [
        .heading(level: 1, text: "見出し"),
        .paragraph("**太字**と`code`と[リンク](https://example.com)の段落。\n2行目。"),
        .list(items: [item("一"), item("一の中", 1), item("二"), item("最初", number: 1), item("次", number: 2)]),
        .quote("引用1\n引用2"),
        .code(language: "swift", text: "let a = 1\n\n# コメント"),
        .table(header: ["名前", "値"], rows: [["a", "1"]]),
        .divider,
    ])
}

@Test func headings() {
    #expect(parse("## 二 ##\n###### 六\n##見出し") == [
        .heading(level: 2, text: "二"), .heading(level: 6, text: "六"), .heading(level: 2, text: "見出し"),
    ])
    #expect(parse("####### 七") == [.paragraph("####### 七")])
    #expect(parse("C# の話\n## ") == [.paragraph("C# の話")])
}

@Test func setextLines() {
    #expect(parse("前\n題\n===\n本文\n---") == [
        .paragraph("前"), .heading(level: 1, text: "題"), .paragraph("本文"), .divider,
    ])
    #expect(parse("\n===") == [.paragraph("===")])
}

@Test(arguments: ["---", "***", "___", "* * *", "----------"])
func dividers(line: String) {
    #expect(parse(line) == [.divider])
}

@Test func lists() {
    #expect(parse("* a\n+ b") == [.list(items: [item("a"), item("b")])])
    // 空行を挟んでも、番号は続く
    #expect(parse("1. a\n\n2. b") == [.list(items: [item("a", number: 1), item("b", number: 2)])])
    // 字下げした続きの行は、前の項目に含める
    #expect(parse("- a\n  続き\n後の段落") == [.list(items: [item("a\n続き")]), .paragraph("後の段落")])
    #expect(parse("- a\n\n  後") == [.list(items: [item("a")]), .paragraph("  後")])
    // タブは4つの空白。字下げの深さが段になる
    #expect(parse("- a\n\t- b\n        - c\n    - d\n- e") == [
        .list(items: [item("a"), item("b", 1), item("c", 2), item("d", 1), item("e")]),
    ])
    // 番号と記号が混ざっても1つのリスト。番号は書かれたまま
    #expect(parse("1. a\n   - b\n2) c\n- d") == [
        .list(items: [item("a", number: 1), item("b", 1), item("c", number: 2), item("d")]),
    ])
    // コードで切れても、番号は続く
    #expect(parse("1. a\n```\nx\n```\n2. b") == [
        .list(items: [item("a", number: 1)]), .code(language: nil, text: "x"), .list(items: [item("b", number: 2)]),
    ])
    #expect(parse("2.の記録\n-5度") == [.paragraph("2.の記録\n-5度")])
}

@Test func quotes() {
    #expect(parse("> a\n>\n>> b\n後") == [.quote("a\n\n> b"), .paragraph("後")])
}

@Test func codeFences() {
    #expect(parse("~~~\n```\n~~~") == [.code(language: nil, text: "```")])
    #expect(parse("````md\n```\n````") == [.code(language: "md", text: "```")])
    // 字下げしたフェンスは、その分の字下げを除く
    #expect(parse("  ```\n  a\n    b\n  ```") == [.code(language: nil, text: "a\n  b")])
    #expect(parse("```a``` は行内コード") == [.paragraph("```a``` は行内コード")])
}

@Test func unclosedCodeFenceKeepsText() {
    #expect(parse("前\n```sh\necho\n\n# x\n") == [.paragraph("前"), .code(language: "sh", text: "echo\n\n# x")])
}

@Test func raggedTableRowsArePadded() {
    #expect(parse("a|b|c\n-|-|-\n|1|\n|1|2|3|4|\n後") == [
        .table(header: ["a", "b", "c"], rows: [["1", "", ""], ["1", "2", "3 | 4"]]),
        .paragraph("後"),
    ])
}

@Test func tableCellsKeepEscapedPipes() {
    #expect(parse("| a \\| b |\n|---|\n| `x\\|y` |") == [.table(header: ["a | b"], rows: [["`x|y`"]])])
}

// 途中で止まらずに続いた、表の区切りの行（実データに約21万字のものがある）
private let runaway = "| :--- | :" + String(repeating: "-", count: 207_000)

@Test func runawaySeparatorKeepsTheHeaderAsText() {
    #expect(parse("前\n\n| 名前 | 範囲 |\n\(runaway)\n後") == [
        .paragraph("前"), .paragraph("| 名前 | 範囲 |"), .divider, .paragraph("後"),
    ])
    // 列の数が合わないとき
    #expect(parse("| a | b | c |\n\(runaway)") == [.paragraph("| a | b | c |"), .divider])
}

@Test func textAfterARunawaySeparatorIsKept() {
    #expect(parse("| 名前 | 範囲 |\n\(runaway)```json\n[1]\n```\n後") == [
        .paragraph("| 名前 | 範囲 |"), .divider, .code(language: "json", text: "[1]"), .paragraph("後"),
    ])
    #expect(parse("\(runaway)文章") == [.divider, .paragraph("文章")])
}

@Test(arguments: ["|", "- | ", "=", "= - ", "| : "])
func runawayMarksAreADivider(mark: String) {
    let line = String(repeating: mark, count: 300)
    #expect(parse(line) == [.divider])
    #expect(parse("- 項目\n\n\(line)\n後") == [
        .list(items: [.init(indent: 0, number: nil, text: "項目")]), .divider, .paragraph("後"),
    ])
}

@Test func longValidSeparatorIsStillATable() {
    let separator = "|" + String(repeating: "-", count: 150) + "|" + String(repeating: "-", count: 150) + "|"
    #expect(parse("|a|b|\n\(separator)\n|1|2|") == [.table(header: ["a", "b"], rows: [["1", "2"]])])
    #expect(parse("|a|b|\n|-|-|\n|1|2|\n\(runaway)") == [.table(header: ["a", "b"], rows: [["1", "2"]]), .divider])
}

@Test func runawayMarksInCodeAreKept() {
    let line = String(repeating: "=", count: 300) + " 題"
    #expect(parse("```\n\(line)\n```") == [.code(language: nil, text: line)])
}

@Test func pipeLineWithoutSeparatorIsAParagraph() {
    #expect(parse("| a | b |\n| c | d |") == [.paragraph("| a | b |\n| c | d |")])
}

@Test(arguments: [
    "a|b\n-|", "a\n-|-", String(repeating: "a|", count: 31) + "\n" + String(repeating: "-|", count: 31),
])
func tableNeedsMatchingColumnsAndAtMostThirty(source: String) {
    #expect(parse(source) == [.paragraph(source)])
}

@Test func thirtyColumnTableIsATable() {
    let header = String(repeating: "a|", count: 30)
    let separator = String(repeating: "-|", count: 30)
    let cells = Array(repeating: "a", count: 30)
    #expect(parse("\(header)\n\(separator)\n\(header)") == [.table(header: cells, rows: [cells])])
}

@Test func loneFenceIsDropped() {
    #expect(parse("```") == [])
    #expect(parse("前\n```sh") == [.paragraph("前")])
    #expect(parse("~~~\n  \n\n~~~\n後") == [.paragraph("後")])
}

@Test(arguments: [
    "``` これは本文の続きの文章です", "```これは本文。", "```本文 です","```Run this command. Then wait", "```is it ok?", "```done!",
    "~~~ a`b", "```" + String(repeating: "a", count: 41),
])
func textOnAFenceLineIsKept(line: String) {
    #expect(parse(line) == [.paragraph(line)])
}

@Test(arguments: ["Note:", "Note.", "例:", "a,b", "a/b", "(sh)", "python:", ":a.py", "Requirements:"])
func asciiWordWithOtherMarksIsNotAFenceLabel(word: String) {
    let line = "```\(word)"
    #expect(parse(line) == [.paragraph(line)])
}

@Test(arguments: ["c++", "c#", "objective-c", "asp.net", "shell_script", "F90"])
func asciiWordIsAFenceLabel(label: String) {
    #expect(parse("```\(label)\nx\n```") == [.code(language: label, text: "x")])
}

@Test(arguments: ["swift", "python:src/main.py", "js title=app.js", "ts {1,3}", String(repeating: "a", count: 40)])
func infoStringIsKeptWhole(info: String) {
    #expect(parse("``` \(info)\nx\n```") == [.code(language: info, text: "x")])
}

@Test(arguments: ["言語名", "シェル", String(repeating: "あ", count: 12)])
func shortWordIsAFenceLabel(label: String) {
    #expect(parse("```\(label)\nx\n```") == [.code(language: label, text: "x")])
}

@Test(arguments: ["：", "…", "．", "，", "、", "。", "「", "・", ":", "."])
func wordWithPunctuationIsNotAFenceLabel(mark: String) {
    let line = "```本文\(mark)"
    #expect(parse(line) == [.paragraph(line)])
}

@Test func labelOfABlankBlockIsKeptOnlyWhenItHasMoreWords() {
    #expect(parse("```bash npm install") == [.paragraph("bash npm install")])
    #expect(parse("前\n```js title=a.js\n\n```\n後") == [
        .paragraph("前"), .paragraph("js title=a.js"), .paragraph("後"),
    ])
    #expect(parse("```bash\n```") == [])
}

@Test func realBodyWithAJapaneseFenceLabelKeepsCodeAndProseApart() throws {
    let body = try #require(try realBodies().first { $0.contains("```言語名") })
    let blocks = parse(body)
    let code = blocks.compactMap { if case let .code("言語名", text) = $0 { text } else { nil } }
    #expect(code.count == 1)
    #expect(code.first?.hasPrefix("--- name: writing-for-shibayu36") == true)
    #expect(code.first?.hasSuffix("その後に一般化する") == true)
    let prose = paragraphs(body).joined(separator: "\n")
    #expect(prose.contains("このために作ったのが"))
    #expect(prose.contains("また、このスキルには作る過程で見つけた"))
    #expect(!prose.contains("# 私に向けて書く文章"))
}

@Test func oneLineBodyStartingWithAFenceIsKept() {
    let body = "```python を使うと、次のように書けます。`print(1)` です。"
    #expect(parse(body) == [.paragraph(body)])
}

@Test func imageURLCannotSpanLines() {
    #expect(parse("![図](\n本文\n)後") == [.paragraph("![図](\n本文\n)後")])
    #expect(parse("[![図](u)](\n本文)") == [.paragraph("[](\n本文)")])
    // 行末の `\` があっても、URL は次の行へ続かない
    #expect(parse("![a](\\\n本文)後") == [.paragraph("![a](\\\n本文)後")])
}

@Test func setextTitleIsTrimmed() {
    #expect(parse("   題  \n===") == [.heading(level: 1, text: "題")])
}

@Test func rawHTMLStaysText() {
    #expect(parse("<script>alert(1)</script>") == [.paragraph("<script>alert(1)</script>")])
}

@Test func imagesAreRemoved() {
    #expect(parse("前の文。\n\n![図](https://x/y.png)\n\n後の文。") == [.paragraph("前の文。"), .paragraph("後の文。")])
    #expect(parse("前![図](https://x/a_(1).png)後") == [.paragraph("前後")])
    #expect(parse("前\n[![図](https://x/y.png)](https://x)\n後") == [.paragraph("前\n後")])
    #expect(parse("## ![図](u)\n- ![図](u)\n> ![図](u)\n\n![a\n[b]](u)") == [])
    #expect(parse("- ![図](u) 説明") == [.list(items: [item("説明")])])
    #expect(parse("|a|\n|-|\n|![図](u)x|") == [.table(header: ["a"], rows: [["x"]])])
}

@Test func imageSyntaxInCodeOrUnfinishedStays() {
    for text in ["`![a](u)` と ``![b](u) ` ``", "\\![a](u)", "![a] (u)", "![a](u", "Vec![x]"] {
        #expect(parse(text) == [.paragraph(text)])
    }
    #expect(parse("```\n![a](u)\n```") == [.code(language: nil, text: "![a](u)")])
}

@Test func windowsLineEndings() {
    #expect(parse("# a\r\nb\r\n\r\nc") == [.heading(level: 1, text: "a"), .paragraph("b"), .paragraph("c")])
}

private func paragraphs(_ source: String) -> [String] {
    parse(source).compactMap { if case let .paragraph(text) = $0 { text } else { nil } }
}

@Test(arguments: ["。", "！", "？", ". "])
func longParagraphIsSplitAtSentenceEnds(end: String) {
    let sentence = String(repeating: "あ", count: 1000 - end.count) + end
    let source = String(repeating: sentence, count: 7).trimmingCharacters(in: .whitespaces)
    let parts = paragraphs(source)
    #expect(parts.map(\.count).max()! <= 3000)
    #expect(parts.count == 3)
    #expect(parts.first == String(repeating: sentence, count: 3))
    #expect(parts.joined() == source)
}

@Test func longParagraphWithoutSentenceEndIsSplitAtTheLimit() {
    let source = String(repeating: "👨‍👩‍👧", count: 6001)
    let parts = paragraphs(source)
    #expect(parts.map(\.count) == [3000, 3000, 1])
    #expect(parts.joined() == source)
    #expect(paragraphs(String(repeating: "a", count: 3000)).count == 1)
}

// MARK: - 乱数の入力

/// 種が同じなら、同じ列になる乱数（SplitMix64）。
private struct Random: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private func allText(_ block: MarkdownBlock) -> [String] {
    switch block {
    case let .heading(_, text), let .paragraph(text), let .quote(text): [text]
    case let .list(items): items.map(\.text)
    case let .code(language, text): [language ?? "", text]
    case let .table(header, rows): header + rows.flatMap { $0 }
    case .divider: []
    }
}

@Test func randomInputKeepsText() {
    let pieces = ["#", "`", "~", "|", "-", "*", ">", "!", "[", "]", "(", ")", " ", "\n", "あ", "。", "```", "\n|-|\n"]
    var random = Random(state: 1)
    for _ in 0..<5000 {
        let length = Int.random(in: 0...60, using: &random)
        let source = (0..<length).map { _ in pieces.randomElement(using: &random)! }.joined()
        let blocks = parse(source)
        // 画像の書き方と、コードの開始行の言語名がなければ、本文の文字はすべて残る
        let hasLabel = source.split(separator: "\n").contains { line in
            let text = line.drop { $0 == " " }
            return (text.hasPrefix("```") || text.hasPrefix("~~~")) && text.contains("あ")
        }
        if !source.contains("!["), !hasLabel {
            let kept = blocks.flatMap(allText).joined().count { $0 == "あ" }
            #expect(kept == source.count { $0 == "あ" }, "\(source.debugDescription)")
        }
    }
}

// MARK: - 改行が失われた本文

private let sentence = String(repeating: "あ", count: 99) + "。"

@Test func longHeadingLineIsSplitAtInnerMarkers() {
    let body = String(repeating: sentence, count: 7)
    let source = "## 題名" + body + "### 概要 " + "## `## x` の話" + body + "#### 末尾"
    #expect(parse(source) == [
        .paragraph("題名" + String(repeating: sentence, count: 3)),
        .paragraph(String(repeating: sentence, count: 3)),
        .paragraph(sentence),
        .heading(level: 3, text: "概要"),
        .paragraph("`## x` の話" + String(repeating: sentence, count: 3)),
        .paragraph(String(repeating: sentence, count: 3)),
        .paragraph(sentence),
        .heading(level: 4, text: "末尾"),
    ])
}

@Test func headingIsRepairedOnlyOver120Characters() {
    let title = String(repeating: "a", count: 114)
    #expect(parse("## \(title) ## b") == [.heading(level: 2, text: "\(title) ## b")])
    #expect(parse("## \(title) ## bcd") == [.heading(level: 2, text: title), .heading(level: 2, text: "bcd")])
    // 1個や7個の # では分けない
    let long = String(repeating: "a", count: 121) + " # b ####### c"
    #expect(parse("## \(long)") == [.paragraph(long)])
    // `===` の見出しも同じ扱い
    #expect(parse("\(long)\n===") == [.paragraph(long)])
}

@Test func repairedTextIsNotCutInsideWordsOrCode() {
    let words = String(repeating: "word ", count: 100)
    let code = "`" + String(repeating: "a。", count: 200) + "`"
    let text = words + "end. " + code + words + "end."
    #expect(parse("## " + text) == [.paragraph(words + "end. "), .paragraph(code + words + "end.")])
}

// MARK: - 実データ

private func realBodies() throws -> [String] {
    try realDigests().flatMap(\.articles).compactMap(\.body)
}

@Test func everyRealBodyKeepsNonEmptyOutput() throws {
    let bodies = try realBodies()
    #expect(!bodies.isEmpty)
    for body in bodies {
        let blocks = parse(body)
        #expect(!blocks.isEmpty, "\(body.prefix(80))")
        for case let .paragraph(text) in blocks {
            #expect(!text.isEmpty && text.count <= 3000)
        }
    }
}

@Test func noRealHeadingIsLongerThan120Characters() throws {
    for body in try realBodies() {
        for case let .heading(_, text) in parse(body) {
            #expect(text.count <= 120, "\(text.prefix(80))")
        }
    }
}
