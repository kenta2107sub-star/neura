/// 復習での回答。覚えた、あいまい、忘れた。
public enum ReviewAnswer: Sendable {
    case remembered, unsure, forgot

    /// 画面に並べる順。
    public static let choices: [ReviewAnswer] = [.forgot, .unsure, .remembered]

    public var title: String {
        switch self {
        case .remembered: "覚えた"
        case .unsure: "あいまい"
        case .forgot: "忘れた"
        }
    }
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

    /// `day` に回答した語数。
    static func answered(states: [String: ReviewState], on day: DayKey) -> Int {
        states.values.filter { $0.lastReviewed == day }.count
    }

    /// `day` に出す用語の ID。期限が古い順で、同じなら ID の順。
    /// `available` にない用語は出さない（記録は残る）。
    public static func queue(states: [String: ReviewState], available: Set<String>, on day: DayKey) -> [String] {
        let answered = Self.answered(states: states, on: day)
        return states
            .filter { available.contains($0.key) && $0.value.lastReviewed != day }
            .map { (due: effectiveDue($0.value, on: day), id: $0.key) }
            .filter { $0.due <= day }
            .sorted { ($0.due, $0.id) < ($1.due, $1.id) }
            .prefix(max(dailyLimit - answered, 0))
            .map(\.id)
    }

    /// `day` より後で、次に復習がある日。期限を過ぎて残った用語があれば翌日。
    public static func nextDue(
        states: [String: ReviewState], available: Set<String>, after day: DayKey
    ) -> DayKey? {
        let tomorrow = day.adding(days: 1)
        return states.filter { available.contains($0.key) }
            .map { max(effectiveDue($0.value, on: day), tomorrow) }.min()
    }

    /// 回答した日か、まだ回答していなければ覚え始めた日が、`day` の2日以上先なら、端末の日付が誤っていた記録。
    /// 予定を使わず `day` を期限とする。1日先はタイムゾーンの移動で起こるため、そのままにする。
    private static func effectiveDue(_ state: ReviewState, on day: DayKey) -> DayKey {
        let recorded = state.lastReviewed ?? state.due.adding(days: -intervals[0])
        return day.days(until: recorded) > 1 ? day : state.due
    }
}
