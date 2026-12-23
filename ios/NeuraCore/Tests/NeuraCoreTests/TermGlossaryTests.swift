import NeuraCore
import Testing

private func ids(_ sections: [TermSection]) -> [[String]] {
    sections.map { $0.terms.map(\.id) }
}

@Test func fieldsAreInTheOrderOfTheSpecAndUnknownFieldsAreLast() throws {
    let fields = [
        "未知の分野B", "ロボット・現場", "製造・材料", "未知の分野A", "設計・開発手法", "エージェント・開発ツール", "RAG・データ", "AIの基礎",
    ]
    let glossary = try TermGlossary(terms: fields.map { try makeTerm($0, field: $0) })
    #expect(glossary.sections(matching: "").map(\.field) == [
        "AIの基礎", "RAG・データ", "エージェント・開発ツール", "設計・開発手法", "製造・材料", "ロボット・現場", "未知の分野A", "未知の分野B",
    ])
}

@Test func baseTermsComeFirstThenTheNewestArticleTerms() throws {
    let glossary = try TermGlossary(terms: [
        makeTerm("記事1", origin: .article, addedAt: "2026-12-21"),
        makeTerm("基礎なし"),
        makeTerm("記事3", origin: .article, addedAt: "2026-12-23"),
        makeTerm("基礎2", order: 2),
        makeTerm("記事2", origin: .article, addedAt: "2026-12-22"),
        makeTerm("基礎1", order: 1),
    ])
    #expect(ids(glossary.sections(matching: "")) == [["基礎1", "基礎2", "基礎なし", "記事3", "記事2", "記事1"]])
}

@Test(arguments: [
    ("rag", ["RAG"]), ("ＲＡＧ", ["RAG"]), ("retrieval", ["RAG"]), ("検索拡張生成", ["RAG"]), ("文書を探す", ["RAG"]),
    ("社内の資料", ["RAG"]), ("ﾁｬﾝｸ", ["チャンク"]), ("検索 社内", ["RAG"]), ("検索　チャンク", []), (" ", ["RAG", "チャンク"]),
    ("RAGRetrieval", []), ("見つからない語", []),
])
func searchCoversNamesAndExplanations(query: String, expected: [String]) throws {
    let glossary = try TermGlossary(terms: [
        makeTerm(
            "RAG", fullName: "Retrieval-Augmented Generation", aliases: ["検索拡張生成"], order: 1,
            short: "文書を探す方法", detail: "社内の資料を使う"),
        makeTerm("チャンク", order: 2),
    ])
    #expect(ids(glossary.sections(matching: query)).flatMap { $0 } == expected)
}

@Test func sectionsWithoutAMatchAreNotListed() throws {
    let glossary = try TermGlossary(terms: [makeTerm("LLM", field: "AIの基礎"), makeTerm("RAG", field: "RAG・データ")])
    #expect(glossary.sections(matching: "rag").map(\.field) == ["RAG・データ"])
    #expect(TermGlossary(terms: []).sections(matching: "").isEmpty)
}

@Test func statusTitlesMatchTheSpec() {
    #expect([TermStatus.unlearned, .reviewing, .known].map(\.title) == ["未学習", "復習中", "知っている"])
}

@Test(arguments: [
    (["大きさ", "大きい", "小さい"], "項目: 大きさ、LLM: 大きい、小さい"),
    (["大きさ", "", "小さい"], "項目: 大きさ、小さい"),
    (["大きさ"], "項目: 大きさ"),
    ([], ""),
])
func tableRowIsReadWithTheColumnNames(row: [String], text: String) {
    // 3列目は、名前がない列
    #expect(TermTable(columns: ["項目", "LLM", ""], rows: [row]).spokenText(of: row) == text)
}
