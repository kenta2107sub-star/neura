import NeuraCore
import SwiftData
import XCTest
@testable import Neura

@MainActor
final class RecordStoreTests: XCTestCase {
    private let day = DayKey("2026-12-23")!

    /// 使い終わったら消すフォルダに、記録のファイルを置く。
    /// 開いたままのファイルを消さないように、`body` の中の `ModelContainer` を先に解放する。
    private func withFile(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("records-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try autoreleasepool {
            try body(directory.appendingPathComponent("Records.store"))
        }
    }

    private func open(_ url: URL) throws -> RecordStore {
        try RecordStore(container: RecordStore.container(at: url))
    }

    private func insertUnknownStatus(in container: ModelContainer) throws {
        let context = ModelContext(container)
        context.insert(TermRecord(
            termID: "rag", status: "mastered", stage: 5, due: "2027-01-01", lastReviewed: nil))
        try context.save()
    }

    /// 保存されている行の状態。行は `ModelContext` より長く使えないので、値だけを返す。
    private func storedStatuses(in container: ModelContainer) throws -> [String: String] {
        let context = ModelContext(container)
        return try withExtendedLifetime(context) {
            let rows = try context.fetch(FetchDescriptor<TermRecord>())
            return Dictionary(uniqueKeysWithValues: rows.map { ($0.termID, $0.status) })
        }
    }

    func testRecordsSurviveReopen() throws {
        try withFile { url in
            let pick = DailyPick(day: day, termID: "rag", origin: .base, isResolved: true)
            try autoreleasepool {
                let store = try open(url)
                try store.startReview("rag", on: day)
                try store.markKnown("llm")
                try store.setDailyPick(DailyPick(day: day, termID: "rag", origin: .base, isResolved: false))
                try store.setDailyPick(pick)
                try store.markRead("https://example.com/a")
                try store.toggleFavorite("https://example.com/a")
                try store.toggleFavorite("https://example.com/b")
                try store.toggleFavorite("https://example.com/b")
            }
            let store = try open(url)
            XCTAssertEqual(store.statuses, ["rag": .reviewing, "llm": .known])
            XCTAssertEqual(store.reviewStates, ["rag": ReviewScheduler.start(on: day)])
            XCTAssertEqual(store.dailyPick, pick)
            XCTAssertEqual(store.readArticles, ["https://example.com/a"])
            XCTAssertEqual(store.favorites, ["https://example.com/a"])
        }
    }

    func testAnswerIsSavedImmediately() throws {
        try withFile { url in
            let container = try RecordStore.container(at: url)
            let store = try RecordStore(container: container)
            try store.startReview("rag", on: day)
            let next = day.adding(days: 1)
            try store.answer(.remembered, for: "rag", on: next)
            let expected = ReviewState(stage: 1, due: next.adding(days: 3), lastReviewed: next)
            XCTAssertEqual(store.reviewStates, ["rag": expected])
            XCTAssertEqual(try RecordStore(container: container).reviewStates, ["rag": expected])
        }
    }

    func testRemoveFromReviewReturnsToUnlearned() throws {
        try withFile { url in
            let store = try open(url)
            try store.startReview("rag", on: day)
            try store.removeFromReview("rag")
            XCTAssertTrue(store.statuses.isEmpty)
            let reopened = try open(url)
            XCTAssertTrue(reopened.statuses.isEmpty)
            XCTAssertTrue(reopened.reviewStates.isEmpty)
        }
    }

    /// 新しい版のアプリが書いた状態などを、読めなくても消さない。
    func testUnknownStatusIsUnlearnedAndKept() throws {
        try withFile { url in
            let container = try RecordStore.container(at: url)
            try insertUnknownStatus(in: container)

            let store = try RecordStore(container: container)
            XCTAssertTrue(store.statuses.isEmpty)
            try store.markKnown("llm")
            XCTAssertEqual(try storedStatuses(in: container), ["rag": "mastered", "llm": "known"])
        }
    }
}
