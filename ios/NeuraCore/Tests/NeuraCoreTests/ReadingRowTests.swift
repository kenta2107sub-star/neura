import Testing
@testable import NeuraCore

private func contents(_ body: String) -> [ReadingRow.Content] {
    Reading(body: body).rows.map(\.content)
}

private func item(_ text: String, title: String? = nil, _ indent: Int = 0, number: Int? = nil) -> ReadingListItem {
    ReadingListItem(indent: indent, number: number, title: title, text: text)
}

// 実際の記事と同じ形。題名の行、番号付きの見出し、小見出し
private let numberedBody = """
    メーター読み取り、専用OCRじゃなくLLMでいい？ 比べた

    TL;DR
    - 精度は LLM が上。 上4桁の一致は90%

    1. 課題：検針の転記を、写真で自動化したい
    分電盤を記録しています。

    6. 考察
    6.1 LLM が優位と考えられる
    場面が3つあります。
    - 桁をどうみなすか
    - 何台目のものか
    """

@Test func bodyWithoutMarksIsDividedIntoChapters() {
    let reading = Reading(body: numberedBody)
    #expect(reading.chapterTitles == ["TL;DR", "課題：検針の転記を、写真で自動化したい", "考察"])
    #expect(reading.rows.map(\.content) == [
        .chapter(number: 1, title: "TL;DR"),
        .list([item("上4桁の一致は90%", title: "精度は LLM が上")]),
        .chapter(number: 2, title: "課題：検針の転記を、写真で自動化したい"),
        .paragraph("分電盤を記録しています。"),
        .chapter(number: 3, title: "考察"),
        .subheading("LLM が優位と考えられる"),
        .paragraph("場面が3つあります。"),
        .list([item("桁をどうみなすか"), item("何台目のものか")]),
    ])
    #expect(reading.rows.map(\.chapter) == [1, 1, 2, 2, 3, 3, 3, 3])
    #expect(reading.rows.map(\.id) == Array(0..<8))
}

@Test func everyKindOfBlockBecomesARow() {
    #expect(contents("文。\n\n> 引用\n\n```sh\nls\n```\n\n|a|b|\n|-|-|\n|1|2|\n\n---\n\n1. 一\n   - 二\n2. 三") == [
        .paragraph("文。"), .quote("引用"), .code(language: "sh", text: "ls", copyText: "ls"),
        .table(header: ["a", "b"], rows: [["1", "2"]]), .divider,
        .list([item("一", number: 1), item("二", 1), item("三", number: 2)]),
    ])
    #expect(contents("").isEmpty)
}

@Test func paragraphIsDividedAtSentences() {
    let sentence = String(repeating: "あ", count: 59) + "。"
    #expect(contents(sentence + sentence) == [.paragraph(sentence), .paragraph(sentence)])
}

// MARK: - 章

@Test func topHeadingsAreChapters() {
    let reading = Reading(body: "## 1. A\n文。\n### 小\n文。\n## 2．B\n文。")
    #expect(reading.chapterTitles == ["A", "B"])
    #expect(reading.rows.map(\.content).contains(.subheading("小")))
}

/// 「3.1 …」の番号も、アプリの章の番号とずれるので外す。小見出しの「1. 」は残す。
@Test func numberOfASectionIsRemovedOnce() {
    let reading = Reading(body: "## 3. A\n文。\n### 3-1 小\n文。\n### 1. 手順\n文。\n## 4. 2.5 Pro\n文。\n4.1 3.5 Sonnet\n文。")
    #expect(reading.chapterTitles == ["A", "2.5 Pro"])
    let subheadings = reading.rows.compactMap { if case .subheading(let text) = $0.content { text } else { nil } }
    #expect(subheadings == ["小", "1. 手順", "3.5 Sonnet"])
    // 章の番号と合わなければ、番号ではない
    #expect(contents("## 2.5 Pro の紹介\n文。") == [.subheading("2.5 Pro の紹介"), .paragraph("文。")])
    #expect(Reading(body: "## 1. A\n文。\n## 2.5 Pro\n文。\n### 3.5 Sonnet\n文。").chapterTitles == ["A", "2.5 Pro"])
    #expect(contents("## 1. A\n文。\n### 2.5 Pro\n文。\n## B\n文。").contains(.subheading("2.5 Pro")))
}

@Test func decimalsInProseAreKept() {
    #expect(contents("結果。\n1.5 倍になりました\nと報告された。") == [.paragraph("結果。\n1.5 倍になりました\nと報告された。")])
    #expect(contents("導入した結果は\n\n2.5 億円を削減\n\nしたという。").contains(.paragraph("2.5 億円を削減")))
}

@Test func questionOnTheFirstLineIsKept() {
    let question = "自分の端末でモデルを動かすことは、開発者にとって、いま本当に必要なことなのでしょうか"
    for mark in ["？", "?"] {
        let line = "そもそも、" + question + mark
        #expect(contents("\(line)\n\n文。") == [.paragraph(line), .paragraph("文。")])
    }
}

@Test func shortFirstLineIsNotATitle() {
    #expect(Reading(body: "はじめに\n\n文。\n\nまとめ\n\n文。").chapterTitles == ["はじめに", "まとめ"])
    #expect(contents("ニュース\n\n文。") == [.subheading("ニュース"), .paragraph("文。")])
    #expect(contents("届きました\n\n文。") == [.paragraph("届きました"), .paragraph("文。")])
}

@Test func onlyTopHeadingMakesTheNextLevelChapters() {
    #expect(Reading(body: "# 題\n文。\n### A\n文。\n#### 小\n文。\n### B\n文。").chapterTitles == ["題", "A", "B"])
    #expect(Reading(body: "### A\n文。\n## 題\n文。\n### B\n文。").chapterTitles == ["A", "題", "B"])
}

@Test func plainHeadingsAreAtTheChapterLevel() {
    let reading = Reading(body: "# 題\n文。\n### 4. A\n文。\n\nまとめ\n文。\n4.1 小\n文。\n### B\n文。")
    #expect(reading.chapterTitles == ["題", "A", "まとめ", "B"])
    #expect(reading.rows.map(\.content).contains(.subheading("小")))
}

/// 「4.1 …」の形は、章が1つしかなくても、章にしない。
@Test func numberedSubheadingsAreNeverChapters() {
    let reading = Reading(body: "文。\n\n4. 考察\n4.1 小A\n文。\n4.2 小B\n文。")
    #expect(reading.chapterTitles == ["はじめに", "考察"])
}

@Test func textBeforeTheFirstHeadingIsTheIntroduction() {
    let reading = Reading(body: "前の文。\n## A\n文。")
    #expect(reading.chapterTitles == ["はじめに", "A"])
    #expect(reading.rows.first?.content == .chapter(number: 1, title: "はじめに"))
    // 区切り線だけなら、章にしない
    #expect(Reading(body: "---\n## A\n文。\n## B\n文。").chapterTitles == ["A", "B"])
}

@Test func emptyChapterIsJoinedToTheNext() {
    #expect(contents("## A\n## 2. B\n文。\n## C\n---\n## D\n文。") == [
        .chapter(number: 1, title: "A：B"), .paragraph("文。"), .chapter(number: 2, title: "C：D"), .paragraph("文。"),
    ])
}

@Test func longestHeadingIsAChapter() {
    let title = String(repeating: "あ", count: 120)
    #expect(Reading(body: "## \(title)\n文。\n## B\n文。").chapterTitles == [title, "B"])
}

/// 中身のない見出しが続いても、1つの章の題名を長くしすぎない。
@Test func joinedTitleHasALimit() {
    let titles = Reading(body: String(repeating: "## 見出し\n", count: 1_000) + "文。").chapterTitles
    #expect(titles.count > 1)
    #expect(titles.allSatisfy { $0.count <= 120 })
    #expect(titles.joined(separator: "：") == Array(repeating: "見出し", count: 1_000).joined(separator: "："))
}

@Test func lastHeadingWithoutTextIsKeptAsASubheading() {
    #expect(contents("## A\n文。\n## B\n文。\n## C\n## D") == [
        .chapter(number: 1, title: "A"), .paragraph("文。"), .chapter(number: 2, title: "B"), .paragraph("文。"),
        .subheading("C：D"),
    ])
    #expect(contents("## A") == [.subheading("A")])
}

@Test func oneChapterHasNoChapterRow() {
    let reading = Reading(body: "## 1. A\n文。\n\n別の文。")
    #expect(reading.chapterTitles.isEmpty)
    #expect(reading.rows.map(\.content) == [.subheading("1. A"), .paragraph("文。"), .paragraph("別の文。")])
    #expect(reading.rows.allSatisfy { $0.chapter == nil })
}

@Test func numberedListIsNotChapters() {
    #expect(contents("手順は次のとおり。\n\n1. a\n2. b") == [
        .paragraph("手順は次のとおり。"), .list([item("a", number: 1), item("b", number: 2)]),
    ])
    #expect(contents("手順は次のとおり。\n\n1. a\n\n2. b\n\n以上。") == [
        .paragraph("手順は次のとおり。"), .list([item("a", number: 1), item("b", number: 2)]), .paragraph("以上。"),
    ])
}

@Test func headingInCodeIsKept() {
    #expect(contents("文。\n\n```\n\n1. 見出し\n本文\n```") == [
        .paragraph("文。"), .code(language: nil, text: "\n1. 見出し\n本文", copyText: "\n1. 見出し\n本文"),
    ])
}

@Test func bodyWithoutLineBreaksKeepsItsText() {
    let sentence = String(repeating: "あ", count: 99) + "。"
    #expect(contents("## 題名" + sentence + sentence + "## 章A " + "## " + sentence + sentence + "## 章B") == [
        .chapter(number: 1, title: "はじめに"), .paragraph("題名" + sentence), .paragraph(sentence),
        .chapter(number: 2, title: "章A"), .paragraph(sentence), .paragraph(sentence), .subheading("章B"),
    ])
}

// MARK: - リストの項目の見出し

@Test(arguments: [
    ("**名前**：説明", "名前", "説明"), ("**名前:** 説明", "名前", "説明"), ("**量に弱い。**差分", "量に弱い", "差分"), ("**量に弱い。** 差分", "量に弱い", "差分"),
    ("**名前**。説明", "名前", "説明"), ("**名前**. 説明", "名前", "説明"), ("**名前**:\n  説明", "名前", "説明"),
    ("**.NET** 対応", ".NET", "対応"), ("**必要ですか？** はい。", "必要ですか？", "はい。"),
    ("**名前** — 説明", "名前", "— 説明"), ("**名前**", "名前", ""), ("短い文。 続き。 後", "短い文", "続き。 後"),
    ("`a` を使う。 続き", "`a` を使う", "続き"),
])
func listItemHasATitle(source: String, title: String, text: String) {
    #expect(contents("文。\n\n- \(source)") == [.paragraph("文。"), .list([item(text, title: title)])])
}

@Test(arguments: [
    "**Windows 用 Rex** はまだアルファ版です。", "**Fable 5**での検出", "**GPT-5** から移行できる", "**Rust** より速い", "**朝** まで動く",
    "結論は「まず試す。 次に測る」の順", "（注。 補足）の説明", "**GPT-5**.6 の結果",
    "ただの項目", "文。続き", "短い文。", "短。 続き", "**あ** 説明", "説明の**太字**", "**閉じない太字 説明", "太い**字。 途中**です",
    String(repeating: "あ", count: 45) + "。 続き", "**" + String(repeating: "あ", count: 61) + "** 続き",
])
func listItemWithoutATitleKeepsItsText(source: String) {
    #expect(contents("文。\n\n- \(source)") == [.paragraph("文。"), .list([item(source)])])
}

// MARK: - 進み具合

@Test func progressStartsAtZeroAndGrows() {
    let progress = Reading(body: "## A\nあああ。\n\n---\n\n## B\nああああああ。").rows.map(\.progress)
    // 文字数は 1、4、（区切り線は1と数える）1、1、7
    let expected: [Double] = [0, 1, 5, 6, 7].map { $0 / 14 }
    #expect(progress == expected)
}

// MARK: - 実データ

private func letters(_ text: String) -> String {
    text.filter(\.isLetter)
}

private func text(of content: ReadingRow.Content) -> String {
    switch content {
    case .chapter(_, let text), .subheading(let text), .paragraph(let text), .quote(let text), .code(_, let text, _): text
    case .list(let items): items.map { ($0.title ?? "") + $0.text }.joined()
    case .table(let header, let rows): (header + rows.flatMap { $0 }).joined()
    case .divider: ""
    }
}

private func text(of block: MarkdownBlock) -> String {
    switch block {
    case .heading(_, let text), .paragraph(let text), .quote(let text), .code(_, let text): text
    case .list(let items): items.map(\.text).joined()
    case .table(let header, let rows): (header + rows.flatMap { $0 }).joined()
    case .divider: ""
    }
}

@Test func everyRealBodyKeepsItsText() throws {
    for body in try realDigests().flatMap(\.articles).compactMap(\.body) {
        let reading = Reading(body: body)
        let actual = letters(reading.rows.map { text(of: $0.content) }.joined())
        let expected = letters(MarkdownParser.parse(body).map(text).joined())
        // 題名の行は、`PlainHeadings` が空にする。行の数は変わらない
        let lines = body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let changed = PlainHeadings.normalized(body).split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines.count == changed.count)
        let first = try #require(lines.firstIndex { !$0.allSatisfy(\.isWhitespace) })
        let kept = changed[first].isEmpty ? String(expected.dropFirst(letters(String(lines[first])).count)) : expected
        // 「はじめに」は、アプリが足した題名のことがある
        #expect(actual == kept || actual == "はじめに" + kept, "\(body.prefix(80))")

        let progress = reading.rows.map(\.progress)
        #expect(progress.first == 0)
        #expect(zip(progress, progress.dropFirst()).allSatisfy { $0 < $1 } && progress.allSatisfy { $0 < 1 })
        #expect(reading.rows.map(\.id) == Array(reading.rows.indices))
    }
}

@Test func mostDecemberBodiesHaveChapters() throws {
    let digests = try realDigests().filter { $0.date.description.hasPrefix("2026-12") }
    let counts = digests.flatMap(\.articles).compactMap(\.body).map { Reading(body: $0).chapterTitles.count }
    #expect(counts.count { $0 >= 2 } >= 40)
}
