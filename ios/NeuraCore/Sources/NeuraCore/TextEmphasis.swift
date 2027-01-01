/// 本文で太字にする部分。
public enum TextEmphasis {
    private static let digits: Set<Character> = Set("0123456789０１２３４５６７８９")
    /// 「〜」は、入力する環境によって全角の「～」になる。全角の数字には、全角の「，」「．」が付く。
    private static let separators: Set<Character> = [",", ".", "，", "．", "〜", "～", "~"]
    private static let units = ["%", "％", "倍", "ポイント"].map(Array.init)

    /// 「40%」「$13」「11ポイント」「3倍」のような数値の位置。文字（Character）の番号で返す。
    public static func numberRanges(in text: String) -> [Range<Int>] {
        let characters = Array(text)
        var ranges: [Range<Int>] = []
        var index = 0
        while index < characters.count {
            let start = index
            let hasDollar = characters[index] == "$"
            if hasDollar { index += 1 }
            guard index < characters.count, digits.contains(characters[index]) else {
                index = start + 1
                continue
            }
            var end = index
            while index < characters.count,
                  digits.contains(characters[index]) || separators.contains(characters[index]) {
                index += 1
                // 文末の「.」などは含めない
                if digits.contains(characters[index - 1]) { end = index }
            }
            if let unit = units.first(where: { characters[index...].starts(with: $0) }), end == index {
                ranges.append(start..<index + unit.count)
                index += unit.count
            } else if hasDollar {
                ranges.append(start..<end)
            }
        }
        return ranges
    }
}
