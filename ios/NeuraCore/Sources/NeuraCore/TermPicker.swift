/// 用語の学習の状態。記録がない用語は未学習とする。
public enum TermStatus: String, Codable, Sendable {
    case unlearned, reviewing, known
}

/// ある日の「今日覚える用語」。
public struct DailyPick: Codable, Sendable, Equatable {
    public let day: DayKey
    public let termID: String
    public let origin: TermOrigin
    /// 「覚える」か「もう知っている」を押したか。
    public let isResolved: Bool

    public init(day: DayKey, termID: String, origin: TermOrigin, isResolved: Bool) {
        self.day = day
        self.termID = termID
        self.origin = origin
        self.isResolved = isResolved
    }
}

public enum TermPicker {
    /// `today` に出す用語を返す。選べる用語がなければ `nil`。
    public static func pick(
        today: DayKey, terms: [Term], status: [String: TermStatus], previous: DailyPick?
    ) -> DailyPick? {
        // 同じ日は変えない。前の日付が1日だけ先の場合（時差の移動など）も変えない。
        // 2日以上先なら端末の日付が誤っていたとみなし、前の日の用語と同じに扱う
        if let previous, (0...1).contains(today.days(until: previous.day)) { return previous }

        let unlearned = terms.filter { status[$0.id, default: .unlearned] == .unlearned }
        // 未解決のまま日付が変わった用語は、続けて出す
        if let previous, !previous.isResolved, unlearned.contains(where: { $0.id == previous.termID }) {
            return DailyPick(day: today, termID: previous.termID, origin: previous.origin, isResolved: false)
        }

        // 前回と違う側を先に選ぶ。最初は基礎リスト
        let preferred: TermOrigin = previous?.origin == .base ? .article : .base
        let other: TermOrigin = preferred == .base ? .article : .base
        guard let term = next(preferred, in: unlearned) ?? next(other, in: unlearned) else { return nil }
        return DailyPick(day: today, termID: term.id, origin: term.origin, isResolved: false)
    }

    /// 基礎リストは `order` の順、記事の用語は新しい順。同じなら `id` の順。
    private static func next(_ origin: TermOrigin, in terms: [Term]) -> Term? {
        terms.filter { $0.origin == origin }.min { a, b in
            switch origin {
            // `order` がない用語は後にする
            case .base: (a.order ?? .max, a.id) < (b.order ?? .max, b.id)
            case .article: a.addedAt == b.addedAt ? a.id < b.id : a.addedAt > b.addedAt
            }
        }
    }
}
