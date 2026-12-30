import NeuraCore
import Testing

@Test(arguments: [
    ("pip install \u{202E}evil", "pip install <U+202E>evil"),
    ("a\u{2066}b\u{2069}", "a<U+2066>b<U+2069>"),
    ("a\u{200B}b\u{FEFF}", "a<U+200B>b<U+FEFF>"),
    ("a\u{1B}[201~b", "a<U+001B>[201~b"),
    ("a\u{2028}b", "a<U+2028>b"),
    ("a\u{3164}b", "a<U+3164>b"),
    ("a\u{E0041}b", "a<U+E0041>b"),
    ("a\rb", "a<U+000D>b"),
    // 絵文字をつながない位置にある、つなぐ文字
    ("a\u{200D}b", "a<U+200D>b"), ("\u{200D}", "<U+200D>"), ("1\u{200D}2", "1<U+200D>2"),
])
func hiddenCharactersAreRevealed(code: String, shown: String) {
    #expect(HiddenCharacters.contained(in: code))
    #expect(HiddenCharacters.revealed(code) == shown)
    #expect(!HiddenCharacters.contained(in: shown))
}

@Test(arguments: [
    "", "pip install neura\n\tpython -m neura\n", "a\r\nb", "echo 'こんにちは　世界'", "echo ✅ ❤️ 👨‍👩‍👧 🏳️‍🌈 👩🏽‍💻", "葛\u{E0100}城", "e\u{301}",
])
func ordinaryCodeIsUnchanged(code: String) {
    #expect(!HiddenCharacters.contained(in: code))
    #expect(HiddenCharacters.revealed(code) == code)
}

@Test func codeIsRevealedBeforeWrapping() {
    #expect(CodeLayout.parts(of: "a\u{202E}b") == ["a<U+202E>b"])
    let parts = CodeLayout.parts(of: String(repeating: "\u{200B}", count: 1000))
    #expect(parts.joined().contains("<U+200B>"))
    #expect(parts.flatMap { $0.split(separator: "\n") }.allSatisfy { $0.count <= 200 })
}

@Test func articleCodeKeepsTheRawTextForTheCopyCheck() {
    let rows = MarkdownRow.rows(of: "```\na\u{202E}b\n```")
    #expect(rows.map(\.block) == [.code(language: nil, text: "a<U+202E>b")])
    #expect(rows.map(\.copyText) == ["a\u{202E}b"])
}
