import NeuraCore
import Testing

private let day = DayKey("2026-12-23")!

@Test func startingReviewSchedulesTheNextDay() {
    var records = Records()
    records.startReview("RAG", on: day)
    #expect(records.statuses == ["RAG": .reviewing])
    #expect(records.reviewStates == ["RAG": ReviewScheduler.start(on: day)])
}

@Test func startingReviewAgainKeepsTheSchedule() {
    var records = Records()
    records.startReview("RAG", on: day)
    records.answer(.remembered, for: "RAG", on: day.adding(days: 1))
    let before = records
    records.startReview("RAG", on: day.adding(days: 2))
    #expect(records == before)
}

@Test func knownTermHasNoScheduleAndCanBeReviewedAgain() {
    var records = Records()
    records.startReview("RAG", on: day)
    records.markKnown("RAG")
    #expect(records.statuses == ["RAG": .known])
    #expect(records.reviewStates.isEmpty)
    records.startReview("RAG", on: day)
    #expect(records.statuses == ["RAG": .reviewing])
}

@Test func removeFromReviewReturnsToUnlearned() {
    var records = Records()
    records.startReview("RAG", on: day)
    records.removeFromReview("RAG")
    #expect(records == Records())
    // 復習に入っていない用語の状態は変えない
    records.markKnown("RAG")
    records.removeFromReview("RAG")
    #expect(records.statuses == ["RAG": .known])
}

@Test func onlyTheFirstAnswerOfTheDayCounts() {
    var records = Records()
    records.startReview("RAG", on: day)
    let next = day.adding(days: 1)
    records.answer(.remembered, for: "RAG", on: next)
    #expect(records.reviewStates["RAG"] == ReviewState(stage: 1, due: next.adding(days: 3), lastReviewed: next))
    let answered = records
    // ボタンを続けて2回押しても、2段進めない
    records.answer(.remembered, for: "RAG", on: next)
    #expect(records == answered)
}

@Test func answersOutsideReviewAreIgnored() {
    var records = Records()
    records.markKnown("RAG")
    let before = records
    records.answer(.forgot, for: "RAG", on: day)
    records.answer(.forgot, for: "LLM", on: day)
    #expect(records == before)
}

// MARK: - 保存に使う形

@Test func storedTermsRoundTrip() {
    var records = Records()
    records.startReview("new", on: day)
    records.startReview("answered", on: day)
    records.answer(.unsure, for: "answered", on: day.adding(days: 1))
    records.markKnown("known")
    #expect(records.storedTerm("answered") == StoredTerm(
        status: "reviewing", stage: 0, due: "2026-12-25", lastReviewed: "2026-12-24"))
    #expect(records.storedTerm("none") == StoredTerm(status: "unlearned", stage: 0, due: nil, lastReviewed: nil))

    var restored = Records()
    for id in ["new", "answered", "known", "none"] { restored.restore(records.storedTerm(id), for: id) }
    #expect(restored == records)
}

@Test(arguments: [
    StoredTerm(status: "mastered", stage: 3, due: "2026-12-25", lastReviewed: nil),
    StoredTerm(status: "reviewing", stage: 3, due: "2026-02-30", lastReviewed: nil),
    StoredTerm(status: "reviewing", stage: 3, due: nil, lastReviewed: nil),
    StoredTerm(status: "", stage: 0, due: nil, lastReviewed: nil),
])
func unknownStoredValuesAreUnlearned(stored: StoredTerm) {
    var records = Records()
    records.restore(stored, for: "RAG")
    #expect(records == Records())
}
