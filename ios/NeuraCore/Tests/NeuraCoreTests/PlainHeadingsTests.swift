import Testing
@testable import NeuraCore

private func normalized(_ source: String) -> String {
    PlainHeadings.normalized(source)
}

/// 前後に本文を置いて、その行が見出しになるか。1行目は題名とみなされるので、文で始める。
private func isHeading(_ line: String) -> Bool {
    normalized("前の文。\n\n\(line)\n後の文。") != "前の文。\n\n\(line)\n後の文。"
}

@Test func marksNumberedAndPlainHeadings() {
    #expect(normalized("前の文。\n\n1. 課題：転記\n本文。\n1.1 構成\n本文。\n\nまとめ\n\n本文。") == """
        前の文。

        ## 1. 課題：転記
        本文。
        ### 1.1 構成
        本文。

        ## まとめ

        本文。
        """)
    #expect(normalized("前。\n\n1．課題\n文。\n\n1-1 構成\n文。") == "前。\n\n## 1．課題\n文。\n\n### 1-1 構成\n文。")
}

@Test func marksFollowTheChapterLevel() {
    #expect(PlainHeadings.normalized("### 4. A\n文。\n\nまとめ\n4.1 構成\n文。", chapterLevel: 3)
        == "### 4. A\n文。\n\n### まとめ\n#### 4.1 構成\n文。")
}

@Test(arguments: [
    "こんな困りごとはありませんか。", "次のとおり：", "例:", "一つ目、", "やってみよう！", "詳しく説明します", "便利なツールです", "方法を変えました", "試しました。次は`a`",
    "- 項目", "* 項目", "1) 項目", "> 引用", "| a | b |", "---", "***", "・・・", "**強調だけの行**", "`code`", "## 見出し",
    "https://example.com", "![図](https://example.com/a.png)", "  字下げ", "3.5倍です",
    String(repeating: "あ", count: 46),
])
func ordinaryLineIsNotAHeading(line: String) {
    #expect(!isHeading(line))
}

@Test(arguments: [
    "まとめ", "何が変わるのか？", "「自分にはできる」（鈴木氏）", "1.0の新機能（主な10項目）", "1. やってみます", "1. 1000行の壁",
    "■ 背景", String(repeating: "あ", count: 45),
])
func shortLineIsAHeading(line: String) {
    #expect(isHeading(line))
}

@Test func headingNeedsABlankLineBeforeAndTextAfter() {
    for source in ["前。\nまとめ\n本文。", "前。\n1. 課題\n本文。", "前。\n\nまとめ", "前。\n\nまとめ\n\n", "## 4. A\n\n4.1 構成"] {
        #expect(normalized(source) == source)
    }
    // 「4.1 …」の形だけは、前が空行でなくてよい
    #expect(normalized("## 4. A\n前。\n4.1 構成\n本文。") == "## 4. A\n前。\n### 4.1 構成\n本文。")
}

/// 小数で始まる行から、数字を消さない。
@Test(arguments: [
    "前。\n処理時間は以前の\n1.5 倍になりました\nと報告された。", "前。\n\n2.5 億円を削減\n\nしたという。", "## 1. A\n文。\n\n2.5 億円を削減\n\n文。",
    "## 1. A\n## 2. B\n文。\n1.5 倍に\n文。", "## 2つの理由\n文。\n2.5 億円を削減\n文。", "## 1. A\n処理時間は\n1.5 倍になりました\n文。",
    "## 1. A\n### 2. 小\n文。\n2.5 億円を削減\n文。",
])
func decimalIsNotASectionNumber(source: String) {
    #expect(normalized(source) == source)
}

@Test(arguments: ["## 4. A", "## 4 A", "# 4．A", "4. A"])
func sectionNumberFollowsTheChapterNumber(chapter: String) {
    let marked = chapter.hasPrefix("#") ? chapter : "## " + chapter
    #expect(normalized("\(chapter)\n文。\n\nまとめ\n文。\n4.1 構成\n文。") == "\(marked)\n文。\n\n## まとめ\n文。\n### 4.1 構成\n文。")
}

@Test func headingEndingWithANumberSignKeepsIt() {
    #expect(contentsOfHeading("移植先は C #") == "移植先は C #")
    #expect(contentsOfHeading("移植先は C#") == "移植先は C#")
}

private func contentsOfHeading(_ line: String) -> String? {
    let blocks = MarkdownParser.parse(normalized("前。\n\n\(line)\n文。"))
    return blocks.compactMap { if case .heading(_, let text) = $0 { text } else { nil } }.first
}

@Test(arguments: [
    "前。\n\n1. a\n2. b\n後", "前。\n\n1. a\n\n2. b", "前。\n\n1. a\n\n2. b\n\n後の文。", "前。\n\n1. a\n\n1. b\n\n後の文。",
    "前。\n\n1. a\n   説明\n\n2. b\n   説明\n\n後の文。", "1. a\n\n2. b\n\n後の文。",
])
func numberedListIsNotHeadings(source: String) {
    #expect(normalized(source) == source)
}

/// 前の章がリストで終わっても、続きの番号でなければ見出し。
@Test func numberedHeadingAfterAListIsAHeading() {
    #expect(normalized("前。\n\n1. a\n2. b\n\n5. 結果\n本文。") == "前。\n\n1. a\n2. b\n\n## 5. 結果\n本文。")
}

@Test func titleLineIsRemoved() {
    #expect(normalized("OCRじゃなくLLMでいい？ 比べた\n\n本文。") == "\n\n本文。")
    #expect(normalized("\nあいうえおかきくけ\r\n\r\n本文。") == "\n\n\n本文。")
    #expect(normalized(String(repeating: "あ", count: 100) + "\n\n本文。") == "\n\n本文。")
}

@Test(arguments: [
    "題名", "題名\n\n", "本文です。\n\n次。", "自分の端末で動かすことは、開発者にとっての長年の夢です。なぜこれが、いま重要なのでしょうか？\n\n次。", "次のとおり：\n\n次。", "- 項目\n\n次。",
    "> 引用\n\n次。", "https://example.com\n\n次。", String(repeating: "あ", count: 101) + "\n\n次。",
])
func firstLineIsKeptUnlessItIsATitle(source: String) {
    #expect(normalized(source) == source)
}

@Test func firstLineCanBeAHeading() {
    #expect(normalized("1. 課題\n\n本文。") == "## 1. 課題\n\n本文。")
    #expect(normalized("1．課題\n\n本文。") == "## 1．課題\n\n本文。")
    // 9字より短ければ、題名ではなく見出し
    #expect(normalized("はじめに\n\n本文。") == "## はじめに\n\n本文。")
    #expect(normalized("あいうえおかきく\n\n本文。") == "## あいうえおかきく\n\n本文。")
    // 次が空行でなければ、題名ではなく見出し
    #expect(normalized("課題\n本文。") == "## 課題\n本文。")
}

@Test func codeAndSetextHeadingsAreUnchanged() {
    for source in [
        "前。\n\n```md\n\n1. 見出し\n本文\n\nまとめ\n本文\n```\n後。", "前。\n\n~~~\n\nまとめ\n\n```\n\nまとめ\n本文\n~~~",
        "前。\n\nまとめ\n===\n本文。", "前。\n\n名前 | 値\n--- | ---\na | b",
    ] {
        #expect(normalized(source) == source)
    }
    #expect(normalized("前。\n\n```\nx\n```\n\nまとめ\n本文。") == "前。\n\n```\nx\n```\n\n## まとめ\n本文。")
}
