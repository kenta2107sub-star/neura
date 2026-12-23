/// 個人の記録の読み書き。変更は、戻る前に保存する。
/// 保存できなければエラーを投げ、記録を変えない。
@MainActor public protocol RecordStoring: AnyObject {
    /// 未学習の用語は含まない。
    var statuses: [String: TermStatus] { get }
    var reviewStates: [String: ReviewState] { get }
    var dailyPick: DailyPick? { get }
    var readArticles: Set<String> { get }
    var favorites: Set<String> { get }

    func startReview(_ termID: String, on day: DayKey) throws
    func markKnown(_ termID: String) throws
    func removeFromReview(_ termID: String) throws
    func answer(_ answer: ReviewAnswer, for termID: String, on day: DayKey) throws
    func setDailyPick(_ pick: DailyPick) throws
    func markRead(_ articleID: String) throws
    func toggleFavorite(_ articleID: String) throws
}

/// 端末に残さない記録。テスト、プレビュー、UI テストで使う。
@MainActor public final class InMemoryRecordStore: RecordStoring {
    private var records: Records
    /// 設定すると、変更のたびにこのエラーを投げる。
    public var saveError: (any Error)?

    public init(_ records: Records = Records()) {
        self.records = records
    }

    public var statuses: [String: TermStatus] { records.statuses }
    public var reviewStates: [String: ReviewState] { records.reviewStates }
    public var dailyPick: DailyPick? { records.dailyPick }
    public var readArticles: Set<String> { records.readArticles }
    public var favorites: Set<String> { records.favorites }

    public func startReview(_ termID: String, on day: DayKey) throws {
        try change { $0.startReview(termID, on: day) }
    }

    public func markKnown(_ termID: String) throws {
        try change { $0.markKnown(termID) }
    }

    public func removeFromReview(_ termID: String) throws {
        try change { $0.removeFromReview(termID) }
    }

    public func answer(_ answer: ReviewAnswer, for termID: String, on day: DayKey) throws {
        try change { $0.answer(answer, for: termID, on: day) }
    }

    public func setDailyPick(_ pick: DailyPick) throws {
        try change { $0.dailyPick = pick }
    }

    public func markRead(_ articleID: String) throws {
        try change { $0.readArticles.insert(articleID) }
    }

    public func toggleFavorite(_ articleID: String) throws {
        try change { $0.toggleFavorite(articleID) }
    }

    private func change(_ body: (inout Records) -> Void) throws {
        if let saveError { throw saveError }
        body(&records)
    }
}
