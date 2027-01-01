import Foundation
import Observation

/// 今日覚える用語と、「覚える」か「知ってる」を押したか。
public struct TodayPick: Sendable, Equatable {
    public let term: Term
    public let isResolved: Bool
}

/// 画面全体で使う状態。取得した内容と個人の記録をまとめ、画面からの操作を受ける。
///
/// 記事は日本の日付、用語と復習は端末の日付で数える。
@MainActor @Observable public final class AppModel {
    // MARK: 取得した内容

    public private(set) var library = ArticleLibrary(digests: [])
    public private(set) var terms: [Term] = []
    public private(set) var glossary = TermGlossary(terms: [])
    public private(set) var matcher = TermMatcher(terms: [])
    public private(set) var articlePictures = ArticlePictures()
    /// 内容を読み込むたびに変わる。内容から計算した結果を、作り直すかの判断に使う。
    public private(set) var contentVersion = 0
    /// 内容を最後に更新できた日時。
    public private(set) var lastUpdated: Date?
    /// 更新を始めるたびに変わる。
    public private(set) var updateCount = 0
    /// 最後の更新の結果。更新中は、画面に出した内容までの結果。
    private var lastResult = SyncResult()

    // MARK: 個人の記録

    public private(set) var reviewStates: [String: ReviewState] = [:]
    public private(set) var readArticles: Set<String> = []
    public private(set) var favorites: Set<String> = []
    /// 記録を保存できなかったときの文面。画面が受け取ったら `nil` に戻す。
    public var errorMessage: String?

    private var statuses: [String: TermStatus] = [:]
    private var pick: DailyPick?
    private var schedule: TermSchedule
    private var termsByID: [String: Term] = [:]
    /// 端末の今日。用語と復習に使う。
    public private(set) var today: DayKey
    /// 日本の今日。記事の日付と比べるために使う。
    public private(set) var todayJST: DayKey
    private var updating: Task<Void, Never>?

    @ObservationIgnored private var lastAttempt: Date?
    /// 前回の更新から、次に自動で更新するまでの時間。
    @ObservationIgnored private var waitTime = AppModel.updateInterval
    @ObservationIgnored private var isLoaded = false
    @ObservationIgnored private var loadCount = 0
    /// 実行中の更新で保存したファイルのうち、画面に出した数。
    @ObservationIgnored private var shownUpdates = 0

    private static let updateInterval: TimeInterval = 15 * 60
    private static let retryInterval: TimeInterval = 60
    private static let japan = TimeZone(identifier: "Asia/Tokyo")!

    private let records: any RecordStoring
    private let store: ContentStore
    private let sync: ContentSync
    private let scheduleFile: TermScheduleFile
    private let deviceTimeZone: @MainActor () -> TimeZone
    private let now: @MainActor () -> Date

    /// `sync` は `store` と同じ保存先を更新するもの。
    public init(
        records: any RecordStoring, store: ContentStore, sync: ContentSync, scheduleFile: TermScheduleFile,
        deviceTimeZone: @escaping @MainActor () -> TimeZone = { .autoupdatingCurrent },
        now: @escaping @MainActor () -> Date = { Date() }
    ) {
        self.records = records
        self.store = store
        self.sync = sync
        self.scheduleFile = scheduleFile
        schedule = scheduleFile.load()
        self.deviceTimeZone = deviceTimeZone
        self.now = now
        today = DayKey(date: now(), timeZone: deviceTimeZone())
        todayJST = DayKey(date: now(), timeZone: Self.japan)
        readRecords()
    }

    // MARK: - 表示する値

    public var hasContent: Bool { !library.articles.isEmpty || !terms.isEmpty }
    public var isUpdating: Bool { updating != nil }

    /// 最後の更新で、取得できないものがあったか。
    public var lastUpdateFailed: Bool { lastResult.failed > 0 }
    /// 最後の更新で、用語を取得できなかったか。まだ公開されていないときは含まない。
    public var termsFailed: Bool { lastResult.termsFailed }

    /// 最後の更新で取得できないものがあったときの文面。
    public var updateFailureText: String? {
        guard lastUpdateFailed else { return nil }
        return lastResult.indexFailed ? "更新できませんでした" : "更新できなかった内容があります"
    }

    /// 選べる用語がないときと、今日の用語が用語集から消えたときは `nil`。
    public var todayPick: TodayPick? {
        guard let pick, let term = termsByID[pick.termID] else { return nil }
        return TodayPick(term: term, isResolved: pick.isResolved)
    }

    /// 今日の用語に「覚える」か「知ってる」を押した後の文面。押す前は `nil`。
    public var todayResultText: String? {
        guard let todayPick, todayPick.isResolved else { return nil }
        return status(of: todayPick.term.id) == .reviewing ? "明日、復習に出ます" : "復習には出しません"
    }

    /// 通知に載せる用語。内容を読み込むまで `nil`。
    public var upcomingTerms: UpcomingTerms? {
        contentVersion == 0 ? nil : UpcomingTerms(pick: pick, schedule: schedule, terms: terms)
    }

    /// 今日の残りの復習。出す順。
    public var reviewQueue: [Term] {
        ReviewScheduler.queue(states: reviewStates, available: Set(termsByID.keys), on: today)
            .compactMap { termsByID[$0] }
    }

    /// 今日より後で、次に復習がある日。
    public var nextReviewDay: DayKey? {
        ReviewScheduler.nextDue(states: reviewStates, available: Set(termsByID.keys), after: today)
    }

    /// 次に復習がある日に出る用語。出す順。
    public var upcomingReviewTerms: [Term] {
        guard let day = nextReviewDay else { return [] }
        return ReviewScheduler.queue(states: reviewStates, available: Set(termsByID.keys), on: day)
            .compactMap { termsByID[$0] }
    }

    /// 今日、復習で答えた用語。
    public var reviewedToday: [Term] {
        terms.filter { reviewStates[$0.id]?.lastReviewed == today }
    }

    /// 集めたカードから、日付で決まる1枚。新しい用語がない日に出す。
    public var showcaseTerm: Term? {
        let collected = terms.filter { status(of: $0.id) != .unlearned }.sorted { $0.id < $1.id }
        guard !collected.isEmpty else { return nil }
        return collected[Int(ArticlePictures.seed(for: today.description) % UInt64(collected.count))]
    }

    public var reviewSummary: ReviewSummary {
        let count = reviewQueue.count
        if count > 0 { return .due(count) }
        return reviewStates.isEmpty ? .nothingAdded : .finished(next: nextReviewDay?.displayText(today: today))
    }

    /// 今日の復習の何語目か。途中で閉じても、続きの番号になる。
    public var reviewProgress: (position: Int, total: Int) {
        let answered = ReviewScheduler.answered(states: reviewStates, on: today)
        return (answered + 1, answered + reviewQueue.count)
    }

    /// 回答すると、次にいつ出るか。復習中でない用語は `nil`。
    public func nextIntervalText(after answer: ReviewAnswer, for termID: String) -> String? {
        guard let state = reviewStates[termID] else { return nil }
        let days = today.days(until: ReviewScheduler.apply(answer, to: state, on: today).due)
        return days == 1 ? "明日" : "\(days)日後"
    }

    /// 今日の記事。まだなければ、最新の日の記事。
    public var todaysArticles: (day: DayKey, isToday: Bool, articles: [LibraryArticle])? {
        library.today(jst: todayJST)
    }

    /// 内容を最後に更新できた日時の文面。
    public var lastUpdatedText: String? {
        lastUpdated?.displayText(in: deviceTimeZone(), today: today)
    }

    public func status(of termID: String) -> TermStatus {
        statuses[termID, default: .unlearned]
    }

    /// 用語集にない用語は `nil`。
    public func term(id: String) -> Term? {
        termsByID[id]
    }

    /// 「復習中」と「知っている」の用語の数。用語集から消えた用語は数えない。
    public var collectedCount: Int {
        terms.filter { status(of: $0.id) != .unlearned }.count
    }

    /// 分野ごとの、集めた数と全体の数。知らない分野の用語は、絵と同じように「AIの基礎」で数える。
    public func fieldProgress(_ field: TermField) -> (collected: Int, total: Int) {
        let all = terms.filter { TermField(field: $0.field) == field }
        return (all.filter { status(of: $0.id) != .unlearned }.count, all.count)
    }

    /// 関連する用語のうち、用語集にあるもの。
    public func relatedTerms(to term: Term) -> [Term] {
        var seen: Set = [term.id]
        return term.relatedIDs.filter { seen.insert($0).inserted }.compactMap { termsByID[$0] }
    }

    /// 復習中の用語が次に出る日の文面。
    public func nextReviewText(of termID: String) -> String? {
        guard let state = reviewStates[termID] else { return nil }
        if reviewQueue.contains(where: { $0.id == termID }) { return "今日" }
        return ReviewScheduler.nextDue(states: [termID: state], available: [termID], after: today)?
            .displayText(today: today)
    }

    // MARK: - 読み込みと更新

    /// 端末に保存した内容を読み込む。
    public func load() async {
        loadCount += 1
        let current = loadCount
        // 全記事の読み込みは重いので、画面の処理と分ける
        let content = await Task.detached(priority: .userInitiated) { [store] in Content(store) }.value
        // 後から始めた読み込みのほうが新しい
        guard current == loadCount else { return }
        library = content.library
        terms = content.terms
        glossary = content.glossary
        matcher = content.matcher
        articlePictures = content.articlePictures
        termsByID = Dictionary(uniqueKeysWithValues: content.terms.map { ($0.id, $0) })
        contentVersion += 1
        lastUpdated = content.lastUpdated
        isLoaded = true
        dayChanged()
    }

    /// 新しい内容を取得する。`force` でなければ、前回から15分は何もしない。
    /// 前回に一覧を取得できなかったときは、1分だけ待つ。
    /// `checksAll` なら、直近3日より前の配信も、直されていないかを確かめる。
    /// 更新中に呼ぶと、その更新が終わるのを待つだけで、新しく始めない。
    /// 呼び出した画面が閉じても、更新は続ける。
    public func refresh(force: Bool, checksAll: Bool = false) async {
        if let updating { return await updating.value }
        let start = now()
        if !force, let lastAttempt,
           (0..<waitTime).contains(start.timeIntervalSince(lastAttempt)) { return }
        lastAttempt = start
        updateCount += 1
        let task = Task {
            await update(now: start, checksAll: checksAll)
            updating = nil
        }
        updating = task
        await task.value
    }

    private func update(now start: Date, checksAll: Bool) async {
        shownUpdates = 0
        // 最初の取得は長くかかるので、すべて届くのを待たずに出す。新しい順に届き、後の分は一覧の下に加わる
        let result = await sync.run(now: start, checksAll: checksAll) { await self.show($0) }
        await show(result)
        if !result.indexFailed { lastUpdated = start }
        waitTime = result.indexFailed ? Self.retryInterval : Self.updateInterval
    }

    /// 前に出した後に保存されたものがあれば、読み込んで出す。
    private func show(_ result: SyncResult) async {
        if result.updated > shownUpdates || !isLoaded { await load() }
        shownUpdates = result.updated
        lastResult = result
    }

    private struct Content: Sendable {
        let library: ArticleLibrary
        let terms: [Term]
        let glossary: TermGlossary
        let matcher: TermMatcher
        let articlePictures: ArticlePictures
        let lastUpdated: Date?

        init(_ store: ContentStore) {
            library = ArticleLibrary(digests: store.digests())
            var seen = Set<String>()
            terms = store.terms().filter { seen.insert($0.id).inserted }
            glossary = TermGlossary(terms: terms)
            matcher = TermMatcher(terms: terms)
            articlePictures = ArticlePictures(library: library, matcher: matcher)
            lastUpdated = store.lastUpdated
        }
    }

    /// 日付を読み直し、今日の用語を決める。日付が同じなら、決めた用語は変わらない。
    public func dayChanged() {
        today = DayKey(date: now(), timeZone: deviceTimeZone())
        todayJST = DayKey(date: now(), timeZone: Self.japan)
        let previous = records.dailyPick
        pick = TermPicker.pick(
            today: today, terms: terms, status: statuses, previous: previous, schedule: schedule)
        // 保存できなくても、選んだ用語は出す。次も同じように選ぶので、失敗は知らせない
        if let pick, pick != previous { try? records.setDailyPick(pick) }
        updateSchedule(previous: previous)
    }

    /// 明日からの予定を作り直す。保存できなくても、次に開いたときに選び直せるので、知らせない。
    private func updateSchedule(previous: DailyPick? = nil) {
        guard let pick else { return }
        let updated = TermPicker.plan(
            after: pick, previous: previous, terms: terms, status: statuses, schedule: schedule)
        guard updated != schedule else { return }
        schedule = updated
        try? scheduleFile.save(updated)
    }

    // MARK: - 記録の操作

    /// 今日の用語の「覚える」。
    public func learnToday() {
        guard let todayPick, !todayPick.isResolved else { return }
        addToReview(todayPick.term.id)
    }

    /// 今日の用語の「知ってる」。
    public func knowToday() {
        guard let todayPick, !todayPick.isResolved else { return }
        markKnown(todayPick.term.id)
    }

    public func addToReview(_ termID: String) {
        save {
            try records.startReview(termID, on: deviceDay)
            try resolvePick(termID)
        }
        updateSchedule()
    }

    public func markKnown(_ termID: String) {
        save {
            try records.markKnown(termID)
            try resolvePick(termID)
        }
        updateSchedule()
    }

    public func removeFromReview(_ termID: String) {
        save { try records.removeFromReview(termID) }
        updateSchedule()
    }

    public func answer(_ answer: ReviewAnswer, for termID: String) {
        save { try records.answer(answer, for: termID, on: deviceDay) }
    }

    public func markRead(_ articleID: String) {
        // 開くたびに呼ばれるので、既読なら保存し直さない
        guard !readArticles.contains(articleID) else { return }
        save { try records.markRead(articleID) }
    }

    public func toggleFavorite(_ articleID: String) {
        save { try records.toggleFavorite(articleID) }
    }

    /// 操作した時点の日付。日付が変わった直後は、まだ `today` と違うことがある。
    private var deviceDay: DayKey { DayKey(date: now(), timeZone: deviceTimeZone()) }

    /// 今日の用語なら、押したことを記録する。
    private func resolvePick(_ termID: String) throws {
        guard let pick, pick.termID == termID, !pick.isResolved else { return }
        let resolved = DailyPick(day: pick.day, termID: termID, origin: pick.origin, isResolved: true)
        try records.setDailyPick(resolved)
        self.pick = resolved
    }

    private func save(_ change: () throws -> Void) {
        do {
            try change()
        } catch {
            errorMessage = "記録を保存できませんでした。もう一度お試しください。"
        }
        // 途中まで保存できた場合もあるため、失敗しても読み直す
        readRecords()
    }

    private func readRecords() {
        statuses = records.statuses
        reviewStates = records.reviewStates
        readArticles = records.readArticles
        favorites = records.favorites
    }
}
