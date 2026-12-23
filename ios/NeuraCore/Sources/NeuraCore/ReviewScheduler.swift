/// 復習での回答。覚えた、あいまい、忘れた。
public enum ReviewAnswer: Sendable {
    case remembered, unsure, forgot
}

/// 復習中の用語1件の予定。
public struct ReviewState: Codable, Equatable, Sendable {
    /// `ReviewScheduler.intervals` の何番目か。
    public let stage: Int
    public let due: DayKey
    public let lastReviewed: DayKey?

    public init(stage: Int, due: DayKey, lastReviewed: DayKey?) {
        self.stage = stage
        self.due = due
        self.lastReviewed = lastReviewed
    }
}

public enum ReviewScheduler {
    /// 段ごとの、次に出すまでの日数。
    public static let intervals = [1, 3, 7, 14, 30, 60]
    /// 1日に出す上限。
    public static let dailyLimit = 20

    /// `day` に覚え始めた用語の予定。
    public static func start(on day: DayKey) -> ReviewState {
        ReviewState(stage: 0, due: day.adding(days: intervals[0]), lastReviewed: nil)
    }

    /// 次の日付は、予定の日ではなく回答した `day` から数える。
    public static func apply(_ answer: ReviewAnswer, to state: ReviewState, on day: DayKey) -> ReviewState {
        let last = intervals.count - 1
        // 壊れた記録の段は、範囲内に収める
        let current = min(max(state.stage, 0), last)
        let stage = switch answer {
        case .remembered: min(current + 1, last)
        case .unsure: current
        case .forgot: 0
        }
        return ReviewState(stage: stage, due: day.adding(days: intervals[stage]), lastReviewed: day)
    }

    /// `day` に出す用語の ID。期限が古い順で、同じなら ID の順。
    /// `available` にない用語は出さない（記録は残る）。
    public static func queue(states: [String: ReviewState], available: Set<String>, on day: DayKey) -> [String] {
        let answered = states.values.filter { $0.lastReviewed == day }.count
        return states
            .filter { available.contains($0.key) && $0.value.due <= day && $0.value.lastReviewed != day }
            .sorted { ($0.value.due, $0.key) < ($1.value.due, $1.key) }
            .prefix(max(dailyLimit - answered, 0))
            .map(\.key)
    }

    /// `day` より後で、次に復習がある日。期限を過ぎて残った用語があれば翌日。
    public static func nextDue(
        states: [String: ReviewState], available: Set<String>, after day: DayKey
    ) -> DayKey? {
        let tomorrow = day.adding(days: 1)
        return states.filter { available.contains($0.key) }.map { max($0.value.due, tomorrow) }.min()
    }
}
