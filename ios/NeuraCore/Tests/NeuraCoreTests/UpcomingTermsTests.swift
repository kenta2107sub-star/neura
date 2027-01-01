import Foundation
import NeuraCore
import Testing

private let day = DayKey("2026-12-23")!

private func pick(_ id: String, isResolved: Bool) -> DailyPick {
    DailyPick(day: day, termID: id, origin: .base, isResolved: isResolved)
}

private func makeUpcoming(
    _ pick: DailyPick?, _ terms: [Term], status: [String: TermStatus] = [:]
) -> UpcomingTerms {
    let schedule = pick.map {
        TermPicker.plan(after: $0, previous: nil, terms: terms, status: status, schedule: TermSchedule())
    }
    return UpcomingTerms(pick: pick, schedule: schedule ?? TermSchedule(), terms: terms)
}

/// アプリを開かない日も、4日目に次の用語へ進む。
@Test func unansweredTermContinuesForThreeDays() throws {
    let terms = try [makeTerm("RAG", order: 1), makeTerm("LLM", order: 2)]
    let upcoming = makeUpcoming(pick("RAG", isResolved: false), terms)
    #expect((0..<7).map { upcoming.name(on: day.adding(days: $0)) } == ["RAG", "RAG", "RAG", "LLM", "LLM", "LLM", "RAG"])
    // 前の日の分はない
    #expect(upcoming.name(on: day.adding(days: -1)) == nil)
    // 予定の終わりより先は、最後の用語
    #expect(upcoming.name(on: day.adding(days: 90)) == upcoming.name(on: day.adding(days: 60)))
}

@Test func answeredTermIsFollowedByTheNextOne() throws {
    let terms = try [makeTerm("RAG", order: 1), makeTerm("LLM", order: 2)]
    let upcoming = makeUpcoming(pick("RAG", isResolved: true), terms, status: ["RAG": .reviewing])
    #expect(upcoming.name(on: day) == "RAG")
    #expect(upcoming.name(on: day.adding(days: 1)) == "LLM")
}

@Test func nothingIsShownAfterTheLastTerm() throws {
    let terms = try [makeTerm("RAG", order: 1)]
    let last = makeUpcoming(pick("RAG", isResolved: true), terms, status: ["RAG": .known])
    #expect(last.name(on: day) == "RAG")
    #expect(last.name(on: day.adding(days: 1)) == nil)
    #expect(makeUpcoming(nil, terms).name(on: day) == nil)
    // 用語集から消えた用語
    #expect(makeUpcoming(pick("消えた", isResolved: false), terms).name(on: day) == nil)
}

@Test func noticeStartsWithTheTerm() throws {
    let terms = try [makeTerm("RAG", order: 1, short: "資料を検索してから答える仕組み")]
    let upcoming = makeUpcoming(pick("RAG", isResolved: false), terms)
    let notice = try #require(upcoming.notice(addingTo: "今日の記事 2本", body: "💡 A\n🔬 B", on: day))
    #expect(notice.title == "📖 今日の用語：RAG")
    #expect(notice.body == "資料を検索してから答える仕組み\n\n今日の記事 2本\n💡 A\n🔬 B")
    #expect(upcoming.notice(addingTo: "今日の記事 2本", body: "", on: day.adding(days: -1)) == nil)
}

@Test func upcomingTermsAreReadBack() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    #expect(throws: (any Error).self) { try UpcomingTerms(folder: folder) }
    let saved = makeUpcoming(
        pick("RAG", isResolved: false), try [makeTerm("RAG", order: 1), makeTerm("LLM", order: 2)])
    try saved.write(to: folder)
    #expect(try UpcomingTerms(folder: folder) == saved)
}

/// 前の版のアプリは、今日の分だけを書いた。説明がないこともある。
@Test func fileFromAnEarlierVersionIsRead() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data("{\"entries\":[{\"day\":\"2026-12-23\",\"name\":\"RAG\"}]}".utf8)
        .write(to: folder.appendingPathComponent("upcoming-terms.json"))
    #expect(try UpcomingTerms(folder: folder).name(on: day.adding(days: 9)) == "RAG")
}

@Test(arguments: ["com.example.neura", "com.example.neura.Notification"])
func appAndExtensionShareTheGroup(bundleID: String) {
    #expect(UpcomingTerms.groupID(bundleID: bundleID) == "group.com.example.neura")
}
