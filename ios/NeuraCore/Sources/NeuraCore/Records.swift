/// 個人の記録の全体と、その変わり方。保存の方法は `RecordStoring` を実装する型が決める。
public struct Records: Sendable, Equatable {
    /// 未学習の用語は含まない。
    public private(set) var statuses: [String: TermStatus] = [:]
    /// 復習中の用語だけを含む。
    public private(set) var reviewStates: [String: ReviewState] = [:]
    public var dailyPick: DailyPick?
    /// 記事の `LibraryArticle.id`。
    public var readArticles: Set<String> = []
    public var favorites: Set<String> = []

    public init() {}

    /// すでに復習中なら、予定を変えない。
    public mutating func startReview(_ termID: String, on day: DayKey) {
        guard reviewStates[termID] == nil else { return }
        set(.reviewing, ReviewScheduler.start(on: day), for: termID)
    }

    public mutating func markKnown(_ termID: String) {
        set(.known, nil, for: termID)
    }

    /// 復習中の用語を未学習に戻す。
    public mutating func removeFromReview(_ termID: String) {
        guard reviewStates[termID] != nil else { return }
        set(.unlearned, nil, for: termID)
    }

    /// 復習中でない用語への回答と、同じ日の2回目の回答は数えない。
    public mutating func answer(_ answer: ReviewAnswer, for termID: String, on day: DayKey) {
        guard let state = reviewStates[termID], state.lastReviewed != day else { return }
        reviewStates[termID] = ReviewScheduler.apply(answer, to: state, on: day)
    }

    public mutating func toggleFavorite(_ articleID: String) {
        if favorites.remove(articleID) == nil { favorites.insert(articleID) }
    }

    private mutating func set(_ status: TermStatus, _ review: ReviewState?, for termID: String) {
        statuses[termID] = status == .unlearned ? nil : status
        reviewStates[termID] = review
    }
}

// MARK: - 保存に使う形

/// 用語1件の記録を、データベースに保存できる文字列と数で表したもの。日付は `YYYY-MM-DD`。
public struct StoredTerm: Sendable, Equatable {
    public let status: String
    public let stage: Int
    public let due: String?
    public let lastReviewed: String?

    public init(status: String, stage: Int, due: String?, lastReviewed: String?) {
        self.status = status
        self.stage = stage
        self.due = due
        self.lastReviewed = lastReviewed
    }
}

extension Records {
    public func storedTerm(_ termID: String) -> StoredTerm {
        let review = reviewStates[termID]
        return StoredTerm(
            status: statuses[termID, default: .unlearned].rawValue, stage: review?.stage ?? 0,
            due: review?.due.description, lastReviewed: review?.lastReviewed?.description)
    }

    /// 保存した値を読み込む。状態か予定の日付を読めない用語は、未学習とする。
    public mutating func restore(_ stored: StoredTerm, for termID: String) {
        switch TermStatus(rawValue: stored.status) {
        case .known:
            set(.known, nil, for: termID)
        case .reviewing:
            guard let due = stored.due.flatMap(DayKey.init) else { return }
            let reviewed = stored.lastReviewed.flatMap(DayKey.init)
            set(.reviewing, ReviewState(stage: stored.stage, due: due, lastReviewed: reviewed), for: termID)
        case .unlearned, nil:
            break
        }
    }
}
