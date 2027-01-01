import Foundation
import NeuraCore
import Testing

private let day = DayKey("2026-12-23")!

private func pick(_ id: String, isResolved: Bool) -> DailyPick {
    DailyPick(day: day, termID: id, origin: .base, isResolved: isResolved)
}

@Test func unansweredTermContinues() throws {
    let terms = try [makeTerm("RAG", order: 1), makeTerm("LLM", order: 2)]
    let upcoming = UpcomingTerms(pick: pick("RAG", isResolved: false), terms: terms, status: [:])
    #expect(upcoming.name(on: day) == "RAG")
    #expect(upcoming.name(on: day.adding(days: 5)) == "RAG")
    // 前の日の分はない
    #expect(upcoming.name(on: day.adding(days: -1)) == nil)
}

@Test func answeredTermIsFollowedByTheNextOne() throws {
    let terms = try [makeTerm("RAG", order: 1), makeTerm("LLM", order: 2)]
    let upcoming = UpcomingTerms(pick: pick("RAG", isResolved: true), terms: terms, status: ["RAG": .reviewing])
    #expect(upcoming.name(on: day) == "RAG")
    #expect(upcoming.name(on: day.adding(days: 1)) == "LLM")
}

@Test func nothingIsShownAfterTheLastTerm() throws {
    let terms = try [makeTerm("RAG", order: 1)]
    let upcoming = UpcomingTerms(pick: pick("RAG", isResolved: true), terms: terms, status: ["RAG": .known])
    #expect(upcoming.name(on: day.adding(days: 1)) == nil)
    #expect(UpcomingTerms(pick: nil, terms: terms, status: [:]).name(on: day) == nil)
    // 用語集から消えた用語
    #expect(UpcomingTerms(pick: pick("消えた", isResolved: false), terms: terms, status: [:]).name(on: day) == nil)
}

@Test func noticeStartsWithTheTerm() throws {
    let terms = try [makeTerm("RAG", order: 1, short: "資料を検索してから答える仕組み")]
    let upcoming = UpcomingTerms(pick: pick("RAG", isResolved: false), terms: terms, status: [:])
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
    let upcoming = UpcomingTerms(
        pick: pick("RAG", isResolved: true), terms: try [makeTerm("RAG", order: 1)], status: ["RAG": .known])
    try upcoming.write(to: folder)
    #expect(try UpcomingTerms(folder: folder) == upcoming)
}

@Test(arguments: ["com.example.neura", "com.example.neura.Notification"])
func appAndExtensionShareTheGroup(bundleID: String) {
    #expect(UpcomingTerms.groupID(bundleID: bundleID) == "group.com.example.neura")
}
