import Foundation

/// 続いた文章を、短い段落に分ける。
public enum SentenceSplitter {
    /// 句点で分け、約 `limit` 字ずつにまとめる。かっこ、行内コード、太字の中では分けない。
    /// つなぐと元の文字に戻る（段落の前後の空白を除く）。
    public static func paragraphs(_ text: String, limit: Int = 95) -> [String] {
        var paragraphs: [String] = []
        var paragraph = ""
        var count = 0
        for sentence in sentences(text) {
            if count > 0, count + sentence.count > limit {
                paragraphs.append(paragraph)
                paragraph = ""
                count = 0
            }
            paragraph += String(sentence)
            count += sentence.count
        }
        paragraphs.append(paragraph)
        return paragraphs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// 句点の後で分けた文。つなぐと元の文字に戻る。
    static func sentences(_ text: String) -> [ArraySlice<Character>] {
        let characters = Array(text)
        let spans = Spans(characters)
        var sentences: [ArraySlice<Character>] = []
        var start = 0
        var hasEnded = false
        for (index, character) in characters.enumerated() {
            if "。！？".contains(character), !spans.isEnclosed[index] {
                hasEnded = true
            } else if hasEnded, !spans.closesBold[index], !"」』）)】]”\"".contains(character) {
                if !spans.isBold[index] {
                    sentences.append(characters[start..<index])
                    start = index
                }
                hasEnded = false
            }
        }
        sentences.append(characters[start...])
        return sentences
    }

    /// 文字ごとの、その前で分けてよいかを決める印。閉じていないかっこや記号は、数えない。
    private struct Spans {
        /// かっこか行内コードの中（閉じる記号を含む）。
        let isEnclosed: [Bool]
        /// 太字の中（閉じる記号を含む）。
        let isBold: [Bool]
        let closesBold: [Bool]

        init(_ characters: [Character]) {
            var enclosed: [Range<Int>] = []
            var bold: [Range<Int>] = []
            var closesBold = Array(repeating: false, count: characters.count)
            // 全角と半角のかっこは、組にして使われることがある
            let pairs: [Character: Character] = [
                "）": "（", ")": "（", "」": "「", "』": "『", "】": "【", "]": "[",
            ]
            var openings: [Character: [Int]] = [:]
            var boldStart: Int?
            let codeEnds = Self.codeEnds(in: characters)
            var index = 0
            while index < characters.count {
                let character = characters[index]
                if let end = codeEnds[index] {
                    enclosed.append(index + 1..<end)
                    index = end
                    continue
                }
                if character == "*", index + 1 < characters.count, characters[index + 1] == "*" {
                    if let start = boldStart {
                        bold.append(start + 1..<index + 2)
                        closesBold[index] = true
                        closesBold[index + 1] = true
                        boldStart = nil
                    } else {
                        boldStart = index
                    }
                    index += 2
                    continue
                }
                if "（(「『【[".contains(character) {
                    openings[character == "(" ? "（" : character, default: []].append(index)
                } else if let opening = pairs[character], let start = openings[opening]?.popLast() {
                    enclosed.append(start + 1..<index + 1)
                }
                index += 1
            }
            isEnclosed = Self.marks(enclosed, count: characters.count)
            isBold = Self.marks(bold, count: characters.count)
            self.closesBold = closesBold
        }

        /// 行内コードを始める文字の番号から、コードの次の文字の番号への表。
        private static func codeEnds(in characters: [Character]) -> [Int: Int] {
            guard characters.contains("`") else { return [:] }
            var numbers: [Int: Int] = [:]
            var offset = 0
            for (index, character) in characters.enumerated() {
                numbers[offset] = index
                offset += character.utf8.count
            }
            numbers[offset] = characters.count
            var result: [Int: Int] = [:]
            for (start, end) in MarkdownParser.codeSpanEnds(in: Array(String(characters).utf8)) {
                if let start = numbers[start], let end = numbers[end] { result[start] = end }
            }
            return result
        }

        /// 範囲のどれかに入る文字を true にする。重なる範囲が多くても、文字数に比例する時間で終わる。
        private static func marks(_ ranges: [Range<Int>], count: Int) -> [Bool] {
            var changes = Array(repeating: 0, count: count + 1)
            for range in ranges {
                changes[range.lowerBound] += 1
                changes[range.upperBound] -= 1
            }
            var depth = 0
            return changes.dropLast().map { change in
                depth += change
                return depth > 0
            }
        }
    }
}
