import Foundation
import NeuraCore
import Testing

private let day0 = DayKey("2026-12-23")!

private func state(_ due: Int, stage: Int = 0, reviewed: Int? = nil) -> ReviewState {
    ReviewState(stage: stage, due: day0.adding(days: due), lastReviewed: reviewed.map { day0.adding(days: $0) })
}

private func queue(_ states: [String: ReviewState], available: Set<String>? = nil, on: DayKey = day0) -> [String] {
    ReviewScheduler.queue(states: states, available: available ?? Set(states.keys), on: on)
}

private func nextDue(_ states: [String: ReviewState], available: Set<String>? = nil) -> DayKey? {
    ReviewScheduler.nextDue(states: states, available: available ?? Set(states.keys), after: day0)
}

private func states(_ count: Int, _ prefix: String, _ value: ReviewState) -> [String: ReviewState] {
    Dictionary(uniqueKeysWithValues: (0..<count).map { (String(format: "%@%02d", prefix, $0), value) })
}

@Test func startIsDueTheNextDay() {
    #expect(ReviewScheduler.start(on: day0) == state(1))
}

@Test func rememberedFollowsIntervals() {
    var state = ReviewScheduler.start(on: day0)
    #expect(state.due == day0.adding(days: 1))
    for days in [3, 7, 14, 30, 60, 60] {
        let on = state.due
        state = ReviewScheduler.apply(.remembered, to: state, on: on)
        #expect(state.due == on.adding(days: days))
        #expect(state.lastReviewed == on)
    }
    #expect(state.stage == 5)
}

@Test func unsureRepeatsIntervalAndForgotRestarts() {
    let current = state(0, stage: 2)
    #expect(ReviewScheduler.apply(.unsure, to: current, on: day0) == state(7, stage: 2, reviewed: 0))
    #expect(ReviewScheduler.apply(.forgot, to: current, on: day0) == state(1, stage: 0, reviewed: 0))
}

@Test(arguments: [(Int.min, 0), (-1, 0), (6, 5), (Int.max, 5)])
func damagedStageIsClamped(stage: Int, clamped: Int) {
    let damaged = state(0, stage: stage)
    let normal = state(0, stage: clamped)
    for answer in [ReviewAnswer.remembered, .unsure, .forgot] {
        #expect(ReviewScheduler.apply(answer, to: damaged, on: day0)
            == ReviewScheduler.apply(answer, to: normal, on: day0))
    }
}

@Test func overdueCountsFromAnswerDay() {
    let result = ReviewScheduler.apply(.remembered, to: state(-10, stage: 1), on: day0)
    #expect(result == state(7, stage: 2, reviewed: 0))
}

@Test func queueHasDueTermsOldestFirstThenByID() {
    let all = ["b": state(-1), "a": state(-1), "c": state(-5), "today": state(0), "later": state(1)]
    #expect(queue(all) == ["c", "a", "b", "today"])
}

@Test func queueIsLimitedPerDay() {
    let overdue = states(25, "due", state(-1))
    let answered = states(5, "done", state(3, reviewed: 0))
    let result = queue(overdue.merging(answered) { a, _ in a })
    #expect(result == overdue.keys.sorted().prefix(15).map { $0 })
    // 別の日の回答は数えない
    #expect(queue(overdue.merging(states(5, "done", state(3, reviewed: -1))) { a, _ in a }).count == 20)
}

@Test func queueIsEmptyWhenOverTheLimit() {
    let answered = states(21, "done", state(3, reviewed: 0))
    #expect(queue(answered.merging(["due": state(-1)]) { a, _ in a }) == [])
}

@Test func answeredTodayIsNotQueuedAgain() {
    #expect(queue(["a": state(0, reviewed: 0)]) == [])
}

@Test func missingTermIsNotQueuedButStateRemains() {
    let all = ["gone": state(-1), "here": state(0)]
    #expect(queue(all, available: ["here"]) == ["here"])
    // 用語が戻れば、また出る
    #expect(queue(all) == ["gone", "here"])
}

@Test func clockMovedBackDoesNotRequeueAnsweredTerm() {
    let answered = ReviewScheduler.apply(.forgot, to: state(0), on: day0)
    #expect(queue(["a": answered], on: day0.adding(days: -1)) == [])
}

@Test func nextDueIsTheEarliestLaterDay() {
    #expect(nextDue(["a": state(7, reviewed: 0), "b": state(3, reviewed: 0), "gone": state(2)], available: ["a", "b"]) == day0.adding(days: 3))
}

@Test func nextDueOfLeftoverTermsIsTheNextDay() {
    #expect(nextDue(["a": state(-5), "b": state(3, reviewed: 0)]) == day0.adding(days: 1))
    #expect(nextDue(["a": state(0)]) == day0.adding(days: 1))
}

@Test func nextDueIsNilWithoutAvailableTerms() {
    #expect(nextDue([:]) == nil)
    #expect(nextDue(["gone": state(1)], available: []) == nil)
}

@Test func reviewStateSurvivesEncoding() throws {
    for value in [state(1), state(3, stage: 2, reviewed: 0)] {
        #expect(try JSONDecoder().decode(ReviewState.self, from: JSONEncoder().encode(value)) == value)
    }
}

// 端末の日付が進んでいたときに回答した用語
@Test func reviewDatedInTheFutureIsDueNow() {
    let all = ["wrong": state(400, reviewed: 365), "old": state(-1), "today": state(0), "later": state(1)]
    // 本来の期限は使わず、今日が期限の用語と同じ扱いで並ぶ
    #expect(queue(all) == ["old", "today", "wrong"])
    #expect(queue(["a": state(9, reviewed: 2)]) == ["a"])
}

@Test func reviewOneDayAheadIsNotAffected() {
    // タイムゾーンの移動で起こりうる範囲
    let all = ["a": state(8, reviewed: 1)]
    #expect(queue(all) == [])
    #expect(nextDue(all) == day0.adding(days: 8))
}

@Test func nextDueOfAReviewDatedInTheFutureIsTheNextDay() {
    #expect(nextDue(["wrong": state(400, reviewed: 365), "b": state(3, reviewed: 0)]) == day0.adding(days: 1))
}

// 端末の日付が進んでいたときに覚え始めた用語
@Test func startDatedInTheFutureIsDueNow() {
    let wrong = ReviewScheduler.start(on: day0.adding(days: 365))
    #expect(queue(["wrong": wrong, "old": state(-1), "later": state(1)]) == ["old", "wrong"])
    #expect(nextDue(["wrong": wrong, "b": state(3, reviewed: 0)]) == day0.adding(days: 1))
    #expect(queue(["a": ReviewScheduler.start(on: day0.adding(days: 2))]) == ["a"])
}

@Test func startOneDayAheadIsNotAffected() {
    let all = ["a": ReviewScheduler.start(on: day0.adding(days: 1))]
    #expect(queue(all) == [])
    #expect(nextDue(all) == day0.adding(days: 2))
}
