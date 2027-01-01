import Foundation
import NeuraCore
import Testing

/// 行ごとの一致を「用語:切り出した文字」で返す。範囲が元の文字の位置であることも確かめる。
private func mentions(_ names: [String], in texts: [String]) throws -> [[String]] {
    try mentions(of: names.map { try makeTerm($0) }, in: texts)
}

private func mentions(of terms: [Term], in texts: [String]) -> [[String]] {
    zip(texts, TermMatcher(terms: terms).firstMentions(in: texts)).map { text, row in
        row.map { "\($0.termID):\(String(Array(text)[$0.range]))" }
    }
}

@Test func mentionsNeedWordBoundaryAndCase() throws {
    let texts = ["storage と rag の話", "RAGを使う"]
    #expect(try mentions(["RAG"], in: texts) == [[], ["RAG:RAG"]])
}

@Test func mentionsEachTermOnlyOnce() throws {
    let texts = ["前置き", "MCP と LLM と MCP", "LLM と MCP"]
    #expect(try mentions(["LLM", "MCP"], in: texts) == [[], ["MCP:MCP", "LLM:LLM"], []])
}

@Test func longerNameWinsAndShorterIsFoundLater() throws {
    let texts = ["グラフRAGを使う", "次はRAG"]
    #expect(try mentions(["RAG", "グラフRAG"], in: texts) == [["グラフRAG:グラフRAG"], ["RAG:RAG"]])
}

@Test func shorterNameIsFoundLaterInTheSameRow() throws {
    let texts = ["グラフRAGとグラフRAGとRAG"]
    let found = try TermMatcher(terms: [makeTerm("RAG"), makeTerm("グラフRAG")]).firstMentions(in: texts)
    #expect(found[0].map(\.termID) == ["グラフRAG", "RAG"])
    #expect(found[0].map(\.range) == [0..<6, 14..<17])
}

/// 長い名前の用語をもう下線にした後の行でも、その中の短い名前は取り出さない。
@Test func shorterNameStaysCoveredAfterTheLongerTermWasFound() throws {
    let texts = ["グラフRAG", "またグラフRAG", "RAG"]
    #expect(try mentions(["RAG", "グラフRAG"], in: texts) == [["グラフRAG:グラフRAG"], [], ["RAG:RAG"]])
}

@Test func partlyOverlappingNamesPreferTheLongerOne() throws {
    #expect(try mentions(["機械学習", "学習モデル群"], in: ["機械学習モデル群"]) == [["学習モデル群:学習モデル群"]])
}

@Test func sameNameOfTwoTermsIsGivenToTheFirstTerm() throws {
    let terms = try [makeTerm("A", aliases: ["代理"]), makeTerm("B", aliases: ["代理"])]
    #expect(mentions(of: terms, in: ["代理と代理"]) == [["A:代理"]])
}

@Test func longestOwnNameIsUsed() throws {
    let term = try makeTerm("拡張", aliases: ["検索拡張"])
    #expect(mentions(of: [term], in: ["検索拡張の拡張"]) == [["拡張:検索拡張"]])
}

/// 変換で文字数やバイト数が変わる文字があっても、元の位置を返す。
@Test(arguments: [
    ("RAG", "これはＲＡＧです", "ＲＡＧ"), ("RAG", "👨‍👩‍👧‍👦🇯🇵 の後の RAG", "RAG"), ("チャンク", "ﾊﾞﾗﾊﾞﾗのﾁｬﾝｸ化", "ﾁｬﾝｸ"),
    ("データ", "ﾃﾞｰﾀを使う", "ﾃﾞｰﾀ"), ("RAG", "e\u{301}と\r\nカ\u{3099}の RAG", "RAG"), ("llm", "İß LLM", "LLM"),
    ("ベクトル", "ヘ\u{3099}クトル", "ヘ\u{3099}クトル"),
])
func mentionRangesAreOriginalCharacterOffsets(name: String, text: String, expected: String) throws {
    #expect(try mentions([name], in: [text]) == [["\(name):\(expected)"]])
}

@Test func mentionsKeepTheRowCount() throws {
    #expect(try mentions(["RAG"], in: []) == [])
    #expect(try mentions([], in: ["a", ""]) == [[], []])
    #expect(try mentions(["RAG"], in: ["", "", "RAG", ""]) == [[], [], ["RAG:RAG"], []])
}

/// 名前が行をまたぐ一致はしない。
@Test func mentionsDoNotCrossRows() throws {
    #expect(try mentions(["a\nb"], in: ["a", "b"]) == [[], []])
}
