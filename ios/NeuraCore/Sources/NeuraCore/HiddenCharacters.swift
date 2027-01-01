/// 画面に出ない文字と、並び順を変える文字。コードや本文に混ざると、見たものと違う内容がコピーされる。
public enum HiddenCharacters {
    public static func contained(in text: String) -> Bool {
        let scalars = text.unicodeScalars
        return scalars.indices.contains { isHidden(at: $0, in: scalars) }
    }

    /// 該当する文字を `<U+202E>` の形に置き換え、目に見えるようにする。
    public static func revealed(_ text: String) -> String {
        guard contained(in: text) else { return text }
        let scalars = text.unicodeScalars
        var result = String.UnicodeScalarView()
        for index in scalars.indices {
            if isHidden(at: index, in: scalars) {
                let number = String(scalars[index].value, radix: 16, uppercase: true)
                let zeros = String(repeating: "0", count: max(0, 4 - number.count))
                result.append(contentsOf: "<U+\(zeros)\(number)>".unicodeScalars)
            } else {
                result.append(scalars[index])
            }
        }
        return String(result)
    }

    private static func isHidden(at index: String.Index, in scalars: String.UnicodeScalarView) -> Bool {
        let scalar = scalars[index]
        if scalar.isASCII {
            switch scalar {
            case "\n", "\t": return false
            case "\r":
                let next = scalars.index(after: index)
                return next == scalars.endIndex || scalars[next] != "\n"
            default: return scalar.value < 0x20 || scalar.value == 0x7F
            }
        }
        // 家族の絵文字などは、絵文字どうしをこの文字でつないで1つにする
        if scalar.value == 0x200D { return !joinsEmoji(at: index, in: scalars) }
        switch scalar.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator: return true
        default: break
        }
        if scalar.properties.isVariationSelector { return !selectsForm(at: index, in: scalars) }
        // 点字の空白は、記号に分類されるが何も見えない
        return scalar.properties.isDefaultIgnorableCodePoint || scalar.value == 0x2800
    }

    /// 異体字セレクタが、絵文字か漢字の形を選んでいるか。ほかの文字の後では、何も変わらず見えない。
    private static func selectsForm(at index: String.Index, in scalars: String.UnicodeScalarView) -> Bool {
        guard index != scalars.startIndex else { return false }
        let base = scalars[scalars.index(before: index)]
        if base.isASCII {
            // 1️⃣ のような、囲みの付いた数字と記号
            let next = scalars.index(after: index)
            return "0123456789#*".unicodeScalars.contains(base) && next != scalars.endIndex
                && scalars[next].value == 0x20E3
        }
        return base.properties.isEmoji || base.properties.isIdeographic
    }

    private static func joinsEmoji(at index: String.Index, in scalars: String.UnicodeScalarView) -> Bool {
        let next = scalars.index(after: index)
        guard index != scalars.startIndex, next != scalars.endIndex else { return false }
        var previous = scalars.index(before: index)
        if scalars[previous].value == 0xFE0F, previous != scalars.startIndex {
            previous = scalars.index(before: previous)
        }
        // 数字と記号も `isEmoji` なので、ASCII を除く
        return [scalars[previous], scalars[next]].allSatisfy { !$0.isASCII && $0.properties.isEmoji }
    }
}
