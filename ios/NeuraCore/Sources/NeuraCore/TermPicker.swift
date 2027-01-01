/// 用語の学習の状態。記録がない用語は未学習とする。
public enum TermStatus: String, Codable, Sendable {
    case unlearned, reviewing, known

    public var title: String {
        switch self {
        case .unlearned: "未学習"
        case .reviewing: "復習中"
        case .known: "知っている"
        }
    }
}

/// ある日の「今日覚える用語」。
public struct DailyPick: Codable, Sendable, Equatable {
    public let day: DayKey
    public let termID: String
    public let origin: TermOrigin
    /// 「覚える」か「知ってる」を押したか。
    public let isResolved: Bool

    public init(day: DayKey, termID: String, origin: TermOrigin, isResolved: Bool) {
        self.day = day
        self.termID = termID
        self.origin = origin
        self.isResolved = isResolved
    }
}

public enum TermPicker {
    /// 押さなかった用語を、続けて出す日数。
    public static let daysPerTerm = 3
    /// 何日先まで予定を決めるか。アプリを開かない間も、通知の用語を変えるため。
    public static let daysAhead = 60

    /// `today` に出す用語を返す。選べる用語がなければ `nil`。
    public static func pick(
        today: DayKey, terms: [Term], status: [String: TermStatus], previous: DailyPick?, schedule: TermSchedule
    ) -> DailyPick? {
        // 同じ日は変えない。前の日付が1日だけ先の場合（時差の移動など）も変えない。
        // 2日以上先なら端末の日付が誤っていたとみなし、予定から選ぶ
        if let previous, (0...1).contains(today.days(until: previous.day)) { return previous }

        let candidates = unlearned(terms, status)
        // アプリを開かなかった日の通知と同じ用語にするため、予定を優先する
        if let slot = schedule.slot(on: today), candidates.contains(where: { $0.id == slot.termID }),
           !isAnswered(slot, by: previous) {
            return DailyPick(day: today, termID: slot.termID, origin: slot.origin, isResolved: false)
        }
        var shown = lastShown(in: schedule.slots.filter { $0.day < today })
        if let previous, previous.day < today { shown[previous.termID] = previous.day }
        guard let term = next(after: previous?.origin, in: candidates, shown: shown) else { return nil }
        return DailyPick(day: today, termID: term.id, origin: term.origin, isResolved: false)
    }

    /// `pick` は変えずに、その翌日からの予定を作り直す。`previous` は、`pick` を決める前の記録。
    public static func plan(
        after pick: DailyPick, previous: DailyPick?, terms: [Term], status: [String: TermStatus],
        schedule: TermSchedule
    ) -> TermSchedule {
        // 内容を読み込む前に呼ばれても、予定を消さない
        guard !terms.isEmpty else { return schedule }
        var slots = schedule.slots.filter { $0.day <= pick.day }
        var start = pick.day
        // 予定がないのに前の記録があるのは、前の版から上げた直後。出し始めた日が分からないので、最後の日だったとみなす
        if slots.isEmpty, let previous {
            if previous == pick {
                start = pick.day.adding(days: 1 - daysPerTerm)
            } else if previous.day < pick.day {
                slots.append(.init(day: previous.day, termID: previous.termID, origin: previous.origin))
            }
        }
        if slots.last?.termID != pick.termID {
            slots.removeAll { $0.day == start }
            slots.append(.init(day: start, termID: pick.termID, origin: pick.origin))
        }

        let candidates = unlearned(terms, status)
        let tomorrow = pick.day.adding(days: 1)
        var day = pick.isResolved ? tomorrow : max(tomorrow, slots[slots.count - 1].day.adding(days: daysPerTerm))
        var shown = lastShown(in: slots)
        shown[pick.termID] = pick.day
        var origin = pick.origin
        let end = pick.day.adding(days: daysAhead)
        while day <= end, let term = next(after: origin, in: candidates, shown: shown) {
            slots.append(.init(day: day, termID: term.id, origin: term.origin))
            shown[term.id] = day
            origin = term.origin
            day = day.adding(days: daysPerTerm)
        }
        return TermSchedule(slots: slots)
    }

    private static func unlearned(_ terms: [Term], _ status: [String: TermStatus]) -> [Term] {
        terms.filter { status[$0.id, default: .unlearned] == .unlearned }
    }

    /// 答えた後に未学習へ戻した用語を、予定を保存できていなくても、続けて出さない。
    private static func isAnswered(_ slot: TermSchedule.Slot, by previous: DailyPick?) -> Bool {
        guard let previous, previous.isResolved else { return false }
        return previous.termID == slot.termID && slot.day <= previous.day
    }

    private static func lastShown(in slots: [TermSchedule.Slot]) -> [String: DayKey] {
        Dictionary(slots.map { ($0.termID, $0.day) }, uniquingKeysWith: { max($0, $1) })
    }

    /// 前回と違う側を先に選ぶ。最初は基礎リスト。その側に選べる用語がなければ、もう片方から選ぶ。
    private static func next(after origin: TermOrigin?, in terms: [Term], shown: [String: DayKey]) -> Term? {
        let preferred: TermOrigin = origin == .base ? .article : .base
        let side = terms.filter { $0.origin == preferred }
        // まだ出していない用語が先。なければ、出したのが最も古い用語
        return (side.isEmpty ? terms : side).min { a, b in
            switch (shown[a.id], shown[b.id]) {
            case (nil, nil): return Term.precedes(a, b)
            case (nil, _): return true
            case (_, nil): return false
            case (let first?, let second?): return first == second ? Term.precedes(a, b) : first < second
            }
        }
    }
}
