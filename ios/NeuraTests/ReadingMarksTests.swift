import NeuraCore
import XCTest
@testable import Neura

/// 本文の用語に付けるリンクが、行内コードとほかのリンクを壊さないことの確認。
@MainActor
final class ReadingMarksTests: XCTestCase {
    /// 用語のリンクの、用語と文字。
    private func termLinks(_ source: String, _ marks: [TextMarks]) -> [String] {
        let text = InlineText.attributed(source, marks: marks.first ?? TextMarks())
        return text.runs.compactMap { run in
            run.link.flatMap { TermLink.termID(of: $0) }.map { "\($0):\(String(text[run.range].characters))" }
        }
    }

    private func standardModel() async -> AppModel {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        return model
    }

    func testTermIsLinkedOutsideCodeAndLinks() async {
        let source = "`RAG` と [RAG の記事](https://example.com/rag) の後の RAG。RAG は2回目。"
        let matcher = await standardModel().matcher
        let rows = Reading(body: source).rows
        XCTAssertEqual(rows.count, 1)
        let marks = ReadingMarks(rows: rows, matcher: matcher)
        XCTAssertEqual(termLinks(source, marks[0]), ["rag:RAG"])

        let text = InlineText.attributed(source, marks: marks[0][0])
        XCTAssertEqual(String(text.characters), "RAG と RAG の記事 の後の RAG。RAG は2回目。")
        let links = text.runs.compactMap { run in run.link.map { (String(text[run.range].characters), $0) } }
        XCTAssertEqual(links.map(\.0), ["RAG の記事", "RAG"])
        XCTAssertEqual(links.first?.1, URL(string: "https://example.com/rag"))
        XCTAssertNil(text.runs.first?.link)
    }

    func testTermOnlyInCodeOrLinkIsNotLinked() async {
        let matcher = await standardModel().matcher
        for source in ["`RAG` を使う。", "[RAG](https://example.com/rag) を読む。"] {
            let marks = ReadingMarks(rows: Reading(body: source).rows, matcher: matcher)
            XCTAssertEqual(termLinks(source, marks[0]), [], source)
        }
    }

    /// リストは、項目ごとに見出しと説明の順に印を持つ。
    func testListItemsHaveMarksForTitleAndText() async throws {
        let matcher = await standardModel().matcher
        let rows = Reading(body: "- 探す手順。 最初に探す\n- 出た結果。 RAG で40%短い").rows
        let marks = ReadingMarks(rows: rows, matcher: matcher)[0]
        XCTAssertEqual(marks.count, 4)
        XCTAssertEqual(marks[3].terms.map(\.termID), ["rag"])
        XCTAssertEqual(marks[3].numbers, [5..<8])
        XCTAssertEqual(marks[2], TextMarks())
    }

    /// 数値を太字にしても、元からある取り消し線と斜体は残る。
    func testNumberKeepsExistingEmphasis() {
        func intents(_ source: String) -> [InlinePresentationIntent?] {
            let numbers = TextEmphasis.numberRanges(in: InlineText.searchable(source))
            return InlineText.attributed(source, marks: TextMarks(numbers: numbers))
                .runs.map(\.inlinePresentationIntent)
        }
        XCTAssertEqual(intents("~~$13~~ $9"), [[.strikethrough, .stronglyEmphasized], nil, .stronglyEmphasized])
        XCTAssertEqual(intents("*40%*"), [[.emphasized, .stronglyEmphasized]])
        // 一部だけが斜体の数値
        XCTAssertEqual(intents("*4*0%"), [[.emphasized, .stronglyEmphasized], .stronglyEmphasized])
    }

    func testMarksOutsideTheTextAreIgnored() {
        let text = InlineText.attributed("短い", marks: TextMarks(numbers: [1..<9, 5..<6]))
        XCTAssertEqual(text, InlineText.attributed("短い"))
    }

    func testTermLinkKeepsAnyID() throws {
        for id in ["rag", "llm-slm", "A/B ?#%", "用語"] {
            let url = try XCTUnwrap(TermLink.url(for: id), id)
            XCTAssertEqual(TermLink.termID(of: url), id)
            XCTAssertFalse(url.isWeb)
        }
    }

    func testOtherLinksAreNotTermLinks() throws {
        for text in ["javascript:alert(1)", "https://example.com/rag", "mailto:a@example.com"] {
            XCTAssertNil(TermLink.termID(of: try XCTUnwrap(URL(string: text))), text)
        }
        // 本文に書かれた用語のリンクや javascript は、ただの文字になる
        for text in ["[悪い](javascript:alert)", "[偽物](neura-term://rag)"] {
            XCTAssertTrue(InlineText.attributed(text).runs.allSatisfy { $0.link == nil }, text)
        }
    }

    /// UI テストが使う、章と用語のある本文。
    func testStandardSceneHasAnArticleWithChaptersAndATerm() async throws {
        let model = await standardModel()
        let url = "https://example.com/articles/rag-manual-search"
        let reading = Reading(body: try XCTUnwrap(model.library.article(id: url)?.article.body))
        XCTAssertEqual(reading.chapterTitles, ["背景", "方法", "結果", "まとめ"])
        let marks = ReadingMarks(rows: reading.rows, matcher: model.matcher)
        let linked = reading.rows.filter { row in marks[row.id].contains { !$0.terms.isEmpty } }
        XCTAssertEqual(linked.map(\.chapter), [2])
        let term = try XCTUnwrap(marks[try XCTUnwrap(linked.first).id].first?.terms.first)
        XCTAssertEqual(term.termID, "rag")
        XCTAssertEqual(term.range, 0..<3)
    }
}
