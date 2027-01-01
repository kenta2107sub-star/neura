import Foundation
import NeuraCore
import Testing

private let yesterday = DayKey("2026-12-22")!
private let today = DayKey("2026-12-23")!

private func term(
    _ id: String, _ origin: TermOrigin = .base, order: Int? = nil, addedAt: String = "2026-12-01"
) throws -> Term {
    var object: [String: Any] = [
        "id": id, "name": id, "field": "分野", "kind": "term", "origin": origin.rawValue,
        "short": "一言", "detail": "詳しい説明", "sources": [Any](), "added_at": addedAt,
    ]
    object["order"] = order
    let data = try JSONSerialization.data(withJSONObject: ["schema_version": 1, "terms": [object]])
    return try ContentDecoder.terms(data)[0]
}

/// 順番がばらばらでも選び方が変わらないように、番号の逆順で並べる。
private func sampleTerms() throws -> [Term] {
    try [
        term("old", .article, addedAt: "2026-12-10"),
        term("base3", order: 3),
        term("base2", order: 2),
        term("new", .article, addedAt: "2026-12-20"),
        term("base1", order: 1),
    ]
}

private func previous(
    _ id: String, _ origin: TermOrigin = .base, day: DayKey = yesterday, resolved: Bool = true
) -> DailyPick {
    DailyPick(day: day, termID: id, origin: origin, isResolved: resolved)
}

private func pick(
    _ terms: [Term], status: [String: TermStatus] = [:], previous: DailyPick? = nil,
    schedule: TermSchedule = TermSchedule()
) -> DailyPick? {
    TermPicker.pick(today: today, terms: terms, status: status, previous: previous, schedule: schedule)
}

/// `days` は今日から数えた、出し始める日。
private func schedule(_ slots: (days: Int, id: String, origin: TermOrigin)...) -> TermSchedule {
    TermSchedule(slots: slots.map { .init(day: today.adding(days: $0.days), termID: $0.id, origin: $0.origin) })
}

private func newPick(_ id: String, _ origin: TermOrigin = .base) -> DailyPick {
    DailyPick(day: today, termID: id, origin: origin, isResolved: false)
}

@Test func firstPickIsLowestBaseOrder() throws {
    #expect(try pick(sampleTerms()) == newPick("base1"))
}

@Test func alternatesOrigins() throws {
    let status: [String: TermStatus] = ["base1": .reviewing]
    #expect(try pick(sampleTerms(), status: status, previous: previous("base1")) == newPick("new", .article))
    #expect(try pick(sampleTerms(), status: ["new": .known], previous: previous("new", .article)) == newPick("base1"))
}

@Test func fallsBackWhenOtherSideIsEmpty() throws {
    let base = try sampleTerms().filter { $0.origin == .base }
    #expect(pick(base, status: ["base1": .reviewing], previous: previous("base1")) == newPick("base2"))
    let articles = try sampleTerms().filter { $0.origin == .article }
    #expect(pick(articles, status: ["new": .known], previous: previous("new", .article)) == newPick("old", .article))
    #expect(pick(articles) == newPick("new", .article))
}

@Test func skipsReviewingAndKnown() throws {
    let status: [String: TermStatus] = ["base1": .reviewing, "base2": .known]
    #expect(try pick(sampleTerms(), status: status) == newPick("base3"))
}

@Test(arguments: [true, false])
func sameDayNeverChanges(resolved: Bool) throws {
    let same = previous("base2", day: today, resolved: resolved)
    #expect(try pick(sampleTerms(), previous: same) == same)
    // 状態が変わっても、用語が消えても、その日は変えない
    #expect(try pick(sampleTerms(), status: ["base2": .known], previous: same) == same)
    #expect(pick([], previous: same) == same)
}

@Test func scheduledTermCarriesOver() throws {
    let plan = schedule((-1, "base2", .base), (2, "old", .article))
    let unresolved = previous("base2", resolved: false)
    #expect(try pick(sampleTerms(), previous: unresolved, schedule: plan) == newPick("base2"))
    #expect(try pick(sampleTerms(), status: ["base2": .unlearned], previous: unresolved, schedule: plan)
        == newPick("base2"))
}

/// 前の版は、いつから出しているかを残していない。前の日から残っている用語は、次へ進める。
@Test func unresolvedTermWithoutAScheduleIsReplaced() throws {
    #expect(try pick(sampleTerms(), previous: previous("base1", resolved: false)) == newPick("new", .article))
    // 記事の用語がなくても、同じ用語には戻らない
    let base = try sampleTerms().filter { $0.origin == .base }
    #expect(pick(base, previous: previous("base1", resolved: false)) == newPick("base2"))
}

/// 開かなかった間に進んだ用語を出す。最も新しい用語を選び直さない。
@Test func scheduleWinsAfterDaysAway() throws {
    let plan = schedule((-9, "base1", .base), (-6, "new", .article), (-3, "base2", .base), (0, "old", .article))
    let result = try pick(
        sampleTerms(), previous: previous("base1", day: today.adding(days: -9), resolved: false), schedule: plan)
    #expect(result == newPick("old", .article))
}

@Test func scheduledTermThatCannotBeShownIsReplaced() throws {
    let plan = schedule((-1, "base2", .base))
    let before = previous("base2", resolved: false)
    let terms = try sampleTerms()
    #expect(pick(terms, status: ["base2": .known], previous: before, schedule: plan) == newPick("new", .article))
    #expect(pick(terms.filter { $0.id != "base2" }, previous: before, schedule: plan) == newPick("new", .article))
    // 答えた後に未学習へ戻した用語を、続けて出さない
    #expect(pick(terms, previous: previous("base2"), schedule: plan) == newPick("new", .article))
}

/// 全部出した後は、最も古く出した用語に戻る。
@Test func oldestTermReturnsAfterAllAreShown() throws {
    let base = try sampleTerms().filter { $0.origin == .base }
    let shown = schedule((-9, "base2", .base), (-6, "base1", .base), (-3, "base3", .base))
    #expect(pick(base, previous: previous("base3"), schedule: shown) == newPick("base2"))
}

@Test(arguments: [TermStatus.reviewing, .known])
func resolvedFromGlossaryIsNotCarried(status: TermStatus) throws {
    let result = try pick(sampleTerms(), status: ["base2": status], previous: previous("base2", resolved: false))
    #expect(result == newPick("new", .article))
}

@Test func removedTermIsReplaced() throws {
    #expect(try pick(sampleTerms(), previous: previous("gone", resolved: false)) == newPick("new", .article))
    #expect(try pick(sampleTerms(), previous: previous("gone", .article, resolved: false)) == newPick("base1"))
}

@Test(arguments: [true, false])
func clockMovedBackKeepsPick(resolved: Bool) throws {
    let later = previous("gone", day: DayKey("2026-12-24")!, resolved: resolved)
    #expect(try pick(sampleTerms(), previous: later) == later)
}

private let farFuture = DayKey("2026-12-25")!

@Test func wrongClockReturnsToTheScheduledTerm() throws {
    let later = previous("base2", day: farFuture, resolved: false)
    let plan = schedule((-1, "base1", .base), (2, "base2", .base))
    #expect(try pick(sampleTerms(), previous: later, schedule: plan) == newPick("base1"))
}

@Test(arguments: [true, false])
func wrongClockPicksAnew(resolved: Bool) throws {
    // 解決済み、または未解決でも学習を始めた用語は選び直す
    let later = previous("base2", day: farFuture, resolved: resolved)
    let result = try pick(sampleTerms(), status: ["base2": .reviewing], previous: later)
    #expect(result == newPick("new", .article))
}

@Test func nothingLeftReturnsNil() throws {
    let terms = try sampleTerms()
    let status = Dictionary(uniqueKeysWithValues: terms.map { ($0.id, $0.order == 1 ? TermStatus.known : .reviewing) })
    #expect(pick(terms, status: status) == nil)
    #expect(pick(terms, status: status, previous: previous("base2", resolved: false)) == nil)
    #expect(pick([]) == nil)
}

@Test func baseTermsWithoutOrderComeLastByID() throws {
    let terms = try [term("b"), term("a"), term("z", order: 9)]
    #expect(pick(terms) == newPick("z"))
    #expect(pick(terms, status: ["z": .known]) == newPick("a"))
}

@Test func equalOrderOrAddedAtFallsBackToID() throws {
    #expect(try pick([term("b", order: 1), term("a", order: 1)]) == newPick("a"))
    #expect(try pick([term("b", .article), term("a", .article)]) == newPick("a", .article))
}

@Test func dailyPickSurvivesEncoding() throws {
    let value = previous("base1", .article)
    #expect(try JSONDecoder().decode(DailyPick.self, from: JSONEncoder().encode(value)) == value)
}
