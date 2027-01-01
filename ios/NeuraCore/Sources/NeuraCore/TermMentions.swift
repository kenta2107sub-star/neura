/// 本文に出る用語の位置。
public struct TermMention: Equatable, Sendable {
    public let termID: String
    /// 行の中の、文字（Character）の番号。
    public let range: Range<Int>
}

extension TermMatcher {
    /// 行ごとの表示用の文字（Markdown の記号を除いたもの）を上から調べ、用語ごとに最初の出現だけを返す。結果の数は texts と同じ。
    /// 重なるときは長い名前を優先する。
    public func firstMentions(in texts: [String]) -> [[TermMention]] {
        var result = [[TermMention]](repeating: [], count: texts.count)
        let body = MentionText(texts)
        // 本文にない名前は、重なりを調べる対象から外す
        let names = entries.enumerated().flatMap { term, entry in
            entry.names.compactMap { name in
                body.next(name, term: term, from: 0).map { (name: name, first: $0) }
            }
        }
        for (term, candidates) in Dictionary(grouping: names, by: \.first.term) {
            var next = candidates.map { (name: $0.name, found: Optional($0.first)) }
            // この用語の名前の出現を前から順に取り出し、ほかの用語に隠れない最初のものを使う
            while let best = next.indices.filter({ next[$0].found != nil })
                .min(by: { next[$0].found!.isBefore(next[$1].found!) }) {
                let found = next[best].found!
                if found.row == body.row(of: found.range.upperBound - 1),
                   !names.contains(where: { body.covers($0.name, term: $0.first.term, over: found) }) {
                    let start = body.rowStarts[found.row]
                    let range = found.range.lowerBound - start..<found.range.upperBound - start
                    result[found.row].append(TermMention(termID: entries[term].term.id, range: range))
                    break
                }
                next[best].found = body.next(next[best].name, term: term, from: found.byteOffset + 1)
            }
        }
        return result.map { $0.sorted { $0.range.lowerBound < $1.range.lowerBound } }
    }
}

/// 名前が出た場所。`range` は、全部の行をつないだ文字の番号。
private struct Occurrence {
    let term: Int
    let range: Range<Int>
    let row: Int
    /// 調べた文字列の中の位置。次を探すときに使う。
    let byteOffset: Int

    /// 同じ用語では、前にあるもの、同じ場所なら長いものを先にする。
    func isBefore(_ other: Occurrence) -> Bool {
        (range.lowerBound, -range.count) < (other.range.lowerBound, -other.range.count)
    }

    /// 重なるときに残すほう。長い名前、前にあるもの、用語の順。
    func wins(over other: Occurrence) -> Bool {
        (-range.count, range.lowerBound, term) < (-other.range.count, other.range.lowerBound, other.term)
    }
}

/// 全部の行を改行でつないで変換した文字列と、元の文字の位置の対応。
private struct MentionText {
    private struct Buffer {
        var bytes: [UInt8] = []
        /// 文字ごとの、始まりのバイトの位置。最後に全体の長さを足す。
        var starts: [Int] = []

        /// `offset` のバイトを含む文字の番号。
        func character(at offset: Int) -> Int {
            var low = 0
            var high = starts.count
            while low < high {
                let middle = (low + high) / 2
                if starts[middle] <= offset { low = middle + 1 } else { high = middle }
            }
            return low - 1
        }
    }

    private var cased = Buffer()
    private var folded = Buffer()
    /// 行ごとの、最初の文字の番号。
    private(set) var rowStarts: [Int] = []

    init(_ texts: [String]) {
        // 位置を対応させるために1文字ずつ変換する。同じ文字は一度だけにする
        var cache: [Character: (cased: [UInt8], folded: [UInt8])] = [:]
        var count = 0
        func append(_ character: Character) {
            cased.starts.append(cased.bytes.count)
            folded.starts.append(folded.bytes.count)
            count += 1
            var ascii = character.utf8.makeIterator()
            if let byte = ascii.next(), byte < 0x80, ascii.next() == nil {
                cased.bytes.append(byte)
                folded.bytes.append((0x41...0x5A).contains(byte) ? byte + 0x20 : byte)
                return
            }
            let converted = cache[character] ?? (
                SearchText.bytes(String(character), ignoringCase: false),
                SearchText.bytes(String(character), ignoringCase: true))
            cache[character] = converted
            cased.bytes += converted.cased
            folded.bytes += converted.folded
        }
        for text in texts {
            rowStarts.append(count)
            for character in text { append(character) }
            append("\n")
        }
        cased.starts.append(cased.bytes.count)
        folded.starts.append(folded.bytes.count)
    }

    func row(of character: Int) -> Int {
        var low = 0
        var high = rowStarts.count
        while low < high {
            let middle = (low + high) / 2
            if rowStarts[middle] <= character { low = middle + 1 } else { high = middle }
        }
        return low - 1
    }

    /// `offset` バイト目以降で、最初に名前が出る場所。`limit` を指定すると、その手前で始まるものだけを探す。
    func next(_ name: TermMatcher.Name, term: Int, from offset: Int, limit: Int? = nil) -> Occurrence? {
        let buffer = name.isCaseSensitive ? cased : folded
        let end = limit.map { min($0 + name.bytes.count - 1, buffer.bytes.count) }
        guard let found = SearchText.index(
            of: name.bytes, in: buffer.bytes, from: offset, to: end, wholeWord: name.needsWordBoundary)
        else { return nil }
        let first = buffer.character(at: found)
        let range = first..<buffer.character(at: found + name.bytes.count - 1) + 1
        return Occurrence(term: term, range: range, row: row(of: first), byteOffset: found)
    }

    /// ほかの用語の名前が `target` に重なり、そちらを残すか。重なりうる範囲だけを調べる。
    func covers(_ name: TermMatcher.Name, term: Int, over target: Occurrence) -> Bool {
        guard term != target.term else { return false }
        let buffer = name.isCaseSensitive ? cased : folded
        let limit = buffer.starts[target.range.upperBound]
        var offset = max(buffer.starts[target.range.lowerBound] - name.bytes.count + 1, 0)
        while let found = next(name, term: term, from: offset, limit: limit) {
            if found.range.overlaps(target.range), found.wins(over: target) { return true }
            offset = found.byteOffset + 1
        }
        return false
    }
}
