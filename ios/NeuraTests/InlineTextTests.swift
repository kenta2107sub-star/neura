import XCTest
@testable import Neura

/// 本文の HTML を文字として出し、`http` と `https` のリンクだけを残すことの確認。
@MainActor
final class InlineTextTests: XCTestCase {
    private func links(_ text: AttributedString) -> [URL] {
        text.runs.compactMap(\.link)
    }

    func testHTMLIsShownAsText() {
        // 最後は、見えない文字を見える形に直したもの
        for source in ["<script>alert(1)</script>", "前<b>太字</b>後", "前<U+202E>後"] {
            XCTAssertEqual(String(InlineText.attributed(source).characters), source)
        }
    }

    func testOtherLinksBecomePlainText() {
        for destination in ["javascript:alert", "/relative/page", "mailto:a@example.com"] {
            let text = InlineText.attributed("前[リンク](\(destination))後")
            XCTAssertEqual(String(text.characters), "前リンク後", destination)
            XCTAssertEqual(links(text), [], destination)
        }
    }

    func testWebLinkIsKept() {
        let text = InlineText.attributed("前[悪い](javascript:alert)と[リンク](https://example.com/a)後")
        XCTAssertEqual(String(text.characters), "前悪いとリンク後")
        XCTAssertEqual(links(text), [URL(string: "https://example.com/a")!])
    }
}
