import Foundation
import Testing
@testable import Neura

/// 本文の HTML を文字として出し、`http` と `https` のリンクだけを残すことの確認。
@MainActor
@Suite struct InlineTextTests {
    private func links(_ text: AttributedString) -> [URL] {
        text.runs.compactMap(\.link)
    }

    @Test(arguments: ["<script>alert(1)</script>", "前<b>太字</b>後"])
    func htmlIsShownAsText(source: String) {
        #expect(String(InlineText.attributed(source).characters) == source)
    }

    @Test(arguments: ["javascript:alert", "/relative/page", "mailto:a@example.com"])
    func otherLinksBecomePlainText(destination: String) {
        let text = InlineText.attributed("前[リンク](\(destination))後")
        #expect(String(text.characters) == "前リンク後")
        #expect(links(text).isEmpty)
    }

    @Test func webLinkIsKept() {
        let text = InlineText.attributed("前[悪い](javascript:alert)と[リンク](https://example.com/a)後")
        #expect(String(text.characters) == "前悪いとリンク後")
        #expect(links(text) == [URL(string: "https://example.com/a")!])
    }
}
