import NeuraCore
import Testing

private func numbers(_ text: String) -> [String] {
    TextEmphasis.numberRanges(in: text).map { String(Array(text)[$0]) }
}

@Test func findsNumbersWithUnits() {
    #expect(numbers("差は11ポイント、$1,300で43〜45%") == ["11ポイント", "$1,300", "43〜45%"])
}

@Test(arguments: [
    ("3倍に", ["3倍"]), ("４０％と12.5倍", ["４０％", "12.5倍"]), ("10~20%、5～6倍", ["10~20%", "5～6倍"]),
    ("$13.", ["$13"]), ("$5〜$10", ["$5", "$10"]), ("👨‍👩‍👧 40%", ["40%"]),
    ("１，３００％と１２．５倍", ["１，３００％", "１２．５倍"]), ("40%", ["40%"]),
])
func findsEveryNumberForm(text: String, expected: [String]) {
    #expect(numbers(text) == expected)
}

@Test(arguments: ["13行", "2026年", "$", "$HOME", "%と倍", "版は1.2, 倍にする", ""])
func ignoresOtherNumbers(text: String) {
    #expect(numbers(text) == [])
}
