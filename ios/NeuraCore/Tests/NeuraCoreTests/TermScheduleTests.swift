import Foundation
import NeuraCore
import Testing

private let today = DayKey("2026-12-23")!

private func sampleTerms() throws -> [Term] {
    try [
        makeTerm("base1", order: 1), makeTerm("base2", order: 2), makeTerm("base3", order: 3),
        makeTerm("old", origin: .article, addedAt: "2026-12-10"),
        makeTerm("new", origin: .article, addedAt: "2026-12-20"),
    ]
}

private func pick(
    _ id: String, _ origin: TermOrigin = .base, days: Int = 0, resolved: Bool = false
) -> DailyPick {
    DailyPick(day: today.adding(days: days), termID: id, origin: origin, isResolved: resolved)
}

private func plan(
    after pick: DailyPick, previous: DailyPick? = nil, _ terms: [Term], status: [String: TermStatus] = [:],
    schedule: TermSchedule = TermSchedule()
) -> TermSchedule {
    TermPicker.plan(after: pick, previous: previous, terms: terms, status: status, schedule: schedule)
}

/// 今日から `days` 日の間の、毎日の用語。
private func daily(_ schedule: TermSchedule, days: Range<Int>) -> [String?] {
    days.map { schedule.slot(on: today.adding(days: $0))?.termID }
}

@Test func unansweredTermChangesOnTheFourthDay() throws {
    let result = plan(after: pick("base1"), try sampleTerms())
    #expect(daily(result, days: 0..<7) == ["base1", "base1", "base1", "new", "new", "new", "base2"])
}

@Test func answeredTermChangesTheNextDay() throws {
    let result = plan(after: pick("base1", resolved: true), try sampleTerms(), status: ["base1": .reviewing])
    #expect(daily(result, days: 0..<5) == ["base1", "new", "new", "new", "base2"])
}

/// 2日目に予定を作り直しても、3日の数え直しをしない。
@Test func replanningDoesNotExtendTheTerm() throws {
    let terms = try sampleTerms()
    let first = plan(after: pick("base1"), terms)
    let second = plan(after: pick("base1", days: 1), terms, schedule: first)
    #expect(daily(second, days: 0..<4) == ["base1", "base1", "base1", "new"])
    let third = plan(after: pick("base1", days: 2), terms, schedule: second)
    #expect(daily(third, days: 2..<4) == ["base1", "new"])
}

@Test func termsReturnInTheOrderTheyWereShown() throws {
    let terms = try sampleTerms().filter { $0.origin == .base }
    let ids = plan(after: pick("base1"), terms).slots.map(\.termID)
    #expect(Array(ids.prefix(7)) == ["base1", "base2", "base3", "base1", "base2", "base3", "base1"])
}

@Test func planReaches60DaysAhead() throws {
    let result = plan(after: pick("base1"), try sampleTerms())
    #expect(result.slots.last?.day == today.adding(days: 60))
}

@Test func newTermJoinsFromTheNextChange() throws {
    let terms = try sampleTerms()
    let first = plan(after: pick("base1"), terms)
    let added = try terms + [makeTerm("newest", origin: .article, addedAt: "2026-12-23")]
    let second = plan(after: pick("base1"), added, schedule: first)
    #expect(daily(second, days: 0..<4) == ["base1", "base1", "base1", "newest"])
}

@Test func learnedTermsLeaveThePlan() throws {
    let result = plan(after: pick("base1"), try sampleTerms(), status: ["new": .known, "base2": .reviewing])
    let ids = Set(result.slots.map(\.termID))
    #expect(ids == ["base1", "base3", "old"])
}

@Test func planIsKeptBeforeTheContentIsLoaded() throws {
    let first = plan(after: pick("base1"), try sampleTerms())
    #expect(plan(after: pick("base1"), [], schedule: first) == first)
}

/// 前の版から上げた日。すでに出していた用語は翌日に、新しく選んだ用語は3日後に進む。
@Test func upgradeStartsFromTheEarlierRecord() throws {
    let terms = try sampleTerms()
    let kept = pick("base1")
    #expect(daily(plan(after: kept, previous: kept, terms), days: 0..<2) == ["base1", "new"])

    let replaced = plan(after: pick("new", .article), previous: pick("base1", days: -1), terms)
    #expect(daily(replaced, days: 0..<4) == ["new", "new", "new", "base2"])
    // 前の版で出した用語は、ほかの用語の後に戻る
    #expect(replaced.slots.filter { $0.day > today && $0.origin == .base }.prefix(3).map(\.termID)
        == ["base2", "base3", "base1"])
}

@Test func scheduleFileIsReadBackAndBrokenFileIsEmpty() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = TermScheduleFile(directory: folder)
    #expect(file.load() == TermSchedule())
    let schedule = plan(after: pick("base1"), try sampleTerms())
    try file.save(schedule)
    #expect(file.load() == schedule)
    try Data("{\"slots\":[{\"day\":\"2026-13-99\"}]}".utf8).write(to: folder.appendingPathComponent("TermSchedule.json"))
    #expect(file.load() == TermSchedule())
}
