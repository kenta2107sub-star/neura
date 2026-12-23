import Foundation
import NeuraCore
import SwiftData
import Testing
@testable import Neura

@MainActor
@Suite struct RecordStoreTests {
    private let day = DayKey("2026-12-23")!

    /// 使い終わったら消すフォルダに、記録のファイルを置く。
    private func withFile(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("records-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.appendingPathComponent("Records.store"))
    }

    private func open(_ url: URL) throws -> RecordStore {
        try RecordStore(container: RecordStore.container(at: url))
    }

    @Test func recordsSurviveReopen() throws {
        try withFile { url in
            let pick = DailyPick(day: day, termID: "rag", origin: .base, isResolved: true)
            do {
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
            #expect(store.statuses == ["rag": .reviewing, "llm": .known])
            #expect(store.reviewStates == ["rag": ReviewScheduler.start(on: day)])
            #expect(store.dailyPick == pick)
            #expect(store.readArticles == ["https://example.com/a"])
            #expect(store.favorites == ["https://example.com/a"])
        }
    }

    @Test func answerIsSavedImmediately() throws {
        try withFile { url in
            let container = try RecordStore.container(at: url)
            let store = try RecordStore(container: container)
            try store.startReview("rag", on: day)
            let next = day.adding(days: 1)
            try store.answer(.remembered, for: "rag", on: next)
            let expected = ReviewState(stage: 1, due: next.adding(days: 3), lastReviewed: next)
            #expect(store.reviewStates == ["rag": expected])
            #expect(try RecordStore(container: container).reviewStates == ["rag": expected])
        }
    }

    @Test func removeFromReviewReturnsToUnlearned() throws {
        try withFile { url in
            let store = try open(url)
            try store.startReview("rag", on: day)
            try store.removeFromReview("rag")
            #expect(store.statuses.isEmpty)
            let reopened = try open(url)
            #expect(reopened.statuses.isEmpty)
            #expect(reopened.reviewStates.isEmpty)
        }
    }

    /// 新しい版のアプリが書いた状態などを、読めなくても消さない。
    @Test func unknownStatusIsUnlearnedAndKept() throws {
        try withFile { url in
            let container = try RecordStore.container(at: url)
            let context = ModelContext(container)
            context.insert(TermRecord(
                termID: "rag", status: "mastered", stage: 5, due: "2027-01-01", lastReviewed: nil))
            try context.save()

            let store = try RecordStore(container: container)
            #expect(store.statuses.isEmpty)
            try store.markKnown("llm")
            let rows = try ModelContext(container).fetch(FetchDescriptor<TermRecord>())
            #expect(rows.first { $0.termID == "rag" }?.status == "mastered")
            #expect(rows.count == 2)
        }
    }
}
