import Foundation
import NeuraCore
import Testing

private let day0 = DayKey("2026-12-23")!

/// 用語だけがあるアプリ。用語は ID の順に選ばれる。
@MainActor private final class ReviewApp {
    /// 2026-12-23 12:00 JST。
    private(set) var now = try! Date("2026-12-23T03:00:00Z", strategy: .iso8601)
    let client = FakeClient([:])
    let records = InMemoryRecordStore()
    private(set) var model: AppModel!

    /// `reviewing` は、昨日から覚え始めた用語。
    init(_ directory: URL, reviewing: [String]) throws {
        for id in reviewing { try records.startReview(id, on: day0.adding(days: -1)) }
        let store = ContentStore(directory: directory)
        model = AppModel(
            records: records, store: store,
            sync: ContentSync(store: store, client: client, baseURL: URL(string: "https://example.com/data/")!),
            scheduleFile: TermScheduleFile(directory: directory),
            deviceTimeZone: { TimeZone(identifier: "Asia/Tokyo")! }, now: { [unowned self] in now })
    }

    func serve(_ names: [String]) async {
        await client.set("index.json", .ok(indexData([])))
        await client.set("terms.json", .ok(termsData(names)))
        await model.refresh(force: true)
    }

    /// 時計だけを進める。画面は、日付の変化にまだ気付いていない。
    func advance(days: Double) { now += days * 86_400 }

    func passDay() {
        advance(days: 1)
        model.dayChanged()
    }
}

/// 用語 a、b、c があり、`reviewing` を昨日から覚え始めた。
@MainActor private func withReview(
    of reviewing: [String], _ body: @MainActor (ReviewApp) async throws -> Void
) async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("neura-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let app = try ReviewApp(directory, reviewing: reviewing)
    await app.serve(["a", "b", "c"])
    try await body(app)
}

@MainActor @Suite struct ReviewSessionTests {
    // MARK: - 1枚ずつの進み方

    @Test func answersOneTermAtATime() async throws {
        try await withReview(of: ["a", "b"]) { app in
            var session = ReviewSession()
            #expect(session.current(in: app.model)?.id == "a")
            #expect(!session.isRevealed("a"))
            session.reveal("a")
            #expect(session.isRevealed("a"))
            session.answer(.remembered, for: "a", in: app.model)
            #expect(app.records.reviewStates["a"]?.stage == 1)
            // 次の用語は、答えを隠して始める
            #expect(session.current(in: app.model)?.id == "b")
            #expect(!session.isRevealed("b"))
            session.reveal("b")
            session.answer(.forgot, for: "b", in: app.model)
            #expect(session.current(in: app.model) == nil)
        }
    }

    /// 続けて押したときに、答えを見ていない次の用語や、終わった用語に回答しない。
    @Test func onlyTheRevealedTermCanBeAnswered() async throws {
        try await withReview(of: ["a", "b"]) { app in
            var session = ReviewSession()
            session.answer(.remembered, for: "a", in: app.model)
            #expect(app.records.reviewStates["a"]?.lastReviewed == nil)
            session.reveal("a")
            session.answer(.unsure, for: "a", in: app.model)
            let answered = app.records.reviewStates
            session.answer(.remembered, for: "a", in: app.model)
            session.answer(.remembered, for: "b", in: app.model)
            #expect(app.records.reviewStates == answered)
        }
    }

    @Test func failedSaveKeepsTheSameCard() async throws {
        try await withReview(of: ["a", "b"]) { app in
            var session = ReviewSession()
            session.reveal("a")
            app.records.saveError = CocoaError(.fileWriteOutOfSpace)
            session.answer(.remembered, for: "a", in: app.model)
            #expect(app.model.errorMessage != nil)
            #expect(session.current(in: app.model)?.id == "a")
            #expect(session.isRevealed("a"))
            #expect(app.model.reviewProgress.position == 1)
            app.records.saveError = nil
            session.answer(.remembered, for: "a", in: app.model)
            #expect(session.current(in: app.model)?.id == "b")
        }
    }

    @Test func termThatDisappearsIsSkipped() async throws {
        try await withReview(of: ["a", "b"]) { app in
            var session = ReviewSession()
            session.reveal("a")
            let before = app.records.reviewStates
            await app.serve(["b", "c"])
            #expect(session.current(in: app.model)?.id == "b")
            #expect(!session.isRevealed("b"))
            session.answer(.remembered, for: "a", in: app.model)
            #expect(app.records.reviewStates == before)
        }
    }

    /// 答えを見ている間に、先に出すはずの用語が戻っても、画面の用語を変えない。
    @Test func revealedTermStaysWhenTheOrderChanges() async throws {
        try await withReview(of: ["a", "b"]) { app in
            await app.serve(["b", "c"])
            var session = ReviewSession()
            session.reveal("b")
            await app.serve(["a", "b", "c"])
            #expect(app.model.reviewQueue.map(\.id) == ["a", "b"])
            #expect(session.current(in: app.model)?.id == "b")
            session.answer(.remembered, for: "b", in: app.model)
            #expect(app.records.reviewStates["b"]?.stage == 1)
            #expect(session.current(in: app.model)?.id == "a")
        }
    }

    @Test func dayChangeDuringTheSessionCountsForTheNewDay() async throws {
        try await withReview(of: ["a", "b"]) { app in
            var session = ReviewSession()
            session.reveal("a")
            session.answer(.forgot, for: "a", in: app.model)
            session.reveal("b")
            // 日付が変わったことに、画面がまだ気付いていないとき
            app.advance(days: 1)
            session.answer(.remembered, for: "b", in: app.model)
            #expect(app.records.reviewStates["b"]?.lastReviewed == day0.adding(days: 1))
            app.model.dayChanged()
            // 前の日に忘れた用語が、答えを隠してまた出る
            #expect(session.current(in: app.model)?.id == "a")
            #expect(!session.isRevealed("a"))
            #expect(app.model.reviewProgress == (2, 2))
        }
    }

    // MARK: - 画面に出す文面

    @Test func progressContinuesAfterReturning() async throws {
        try await withReview(of: ["a", "b", "c"]) { app in
            #expect(app.model.reviewProgress == (1, 3))
            app.model.answer(.remembered, for: "a")
            #expect(app.model.reviewProgress == (2, 3))
            app.model.answer(.forgot, for: "b")
            #expect(app.model.reviewProgress == (3, 3))
            // 次の日は、忘れた b と、残っていた c
            app.passDay()
            #expect(app.model.reviewProgress == (1, 2))
        }
    }

    @Test func intervalsAreShownForEachAnswer() async throws {
        try await withReview(of: ["a"]) { app in
            @MainActor func texts() -> [String?] {
                ReviewAnswer.choices.map { app.model.nextIntervalText(after: $0, for: "a") }
            }
            #expect(ReviewAnswer.choices.map(\.title) == ["忘れた", "あいまい", "覚えた"])
            #expect(texts() == ["明日", "明日", "3日後"])
            app.model.answer(.remembered, for: "a")
            #expect(texts() == ["明日", "3日後", "7日後"])
            #expect(app.model.nextIntervalText(after: .forgot, for: "c") == nil)
        }
    }

    @Test func summaryTellsWhatIsLeft() async throws {
        try await withReview(of: []) { app in
            #expect(app.model.reviewSummary == .nothingAdded)
            app.model.addToReview("a")
            #expect(app.model.reviewSummary == .finished(next: "12月24日(木)"))
            app.passDay()
            #expect(app.model.reviewSummary == .due(1))
            app.model.answer(.remembered, for: "a")
            #expect(app.model.reviewSummary == .finished(next: "12月27日(日)"))
            // 復習中の用語が用語集からすべて消えた
            await app.serve(["b"])
            #expect(app.model.reviewSummary == .finished(next: nil))
        }
    }

    @Test func todaysChoiceIsShown() async throws {
        try await withReview(of: []) { app in
            #expect(app.model.todayPick?.term.id == "a")
            #expect(app.model.todayResultText == nil)
            app.model.learnToday()
            #expect(app.model.todayResultText == "明日、復習に出ます")
            // 用語の画面で、後から変えたとき
            app.model.removeFromReview("a")
            #expect(app.model.todayResultText == "復習には出しません")
            app.passDay()
            #expect(app.model.todayResultText == nil)
            app.model.knowToday()
            #expect(app.model.todayResultText == "復習には出しません")
        }
    }
}
