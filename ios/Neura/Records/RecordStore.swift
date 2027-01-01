import Foundation
import NeuraCore
import SwiftData

typealias TermRecord = RecordSchemaV1.TermRecord
typealias DailyPickRecord = RecordSchemaV1.DailyPickRecord
typealias ArticleRecord = RecordSchemaV1.ArticleRecord

/// 端末に保存する個人の記録。変更のたびに、すぐ保存する。
@MainActor
final class RecordStore: RecordStoring {
    private let container: ModelContainer
    private var records: Records

    /// 保存した記録を読めなければエラーを投げる。空の記録として始めない。
    init(container: ModelContainer) throws {
        self.container = container
        let context = ModelContext(container)
        // 読み込んだ行は、`context` がなくなると使えない
        records = try withExtendedLifetime(context) { try Self.read(context) }
    }

    static func container(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: RecordSchemaV1.self)
        return try ModelContainer(
            for: schema, migrationPlan: RecordMigrationPlan.self,
            configurations: [ModelConfiguration(schema: schema, url: url)])
    }

    var statuses: [String: TermStatus] { records.statuses }
    var reviewStates: [String: ReviewState] { records.reviewStates }
    var dailyPick: DailyPick? { records.dailyPick }
    var readArticles: Set<String> { records.readArticles }
    var favorites: Set<String> { records.favorites }

    // MARK: - 変更

    func startReview(_ termID: String, on day: DayKey) throws {
        try changeTerm(termID) { $0.startReview(termID, on: day) }
    }

    func markKnown(_ termID: String) throws {
        try changeTerm(termID) { $0.markKnown(termID) }
    }

    func removeFromReview(_ termID: String) throws {
        try changeTerm(termID) { $0.removeFromReview(termID) }
    }

    func answer(_ answer: ReviewAnswer, for termID: String, on day: DayKey) throws {
        try changeTerm(termID) { $0.answer(answer, for: termID, on: day) }
    }

    func setDailyPick(_ pick: DailyPick) throws {
        try change({ $0.dailyPick = pick }) { _, context in
            if let row = try context.fetch(FetchDescriptor<DailyPickRecord>()).first {
                row.day = pick.day.description
                row.termID = pick.termID
                row.origin = pick.origin.rawValue
                row.isResolved = pick.isResolved
            } else {
                context.insert(DailyPickRecord(
                    day: pick.day.description, termID: pick.termID,
                    origin: pick.origin.rawValue, isResolved: pick.isResolved))
            }
        }
    }

    func markRead(_ articleID: String) throws {
        try changeArticle(articleID) { $0.readArticles.insert(articleID) }
    }

    func toggleFavorite(_ articleID: String) throws {
        try changeArticle(articleID) { $0.toggleFavorite(articleID) }
    }

    // MARK: - 読み込みと保存

    private static func read(_ context: ModelContext) throws -> Records {
        var records = Records()
        for row in try context.fetch(FetchDescriptor<TermRecord>()) {
            let stored = StoredTerm(
                status: row.status, stage: row.stage, due: row.due, lastReviewed: row.lastReviewed)
            records.restore(stored, for: row.termID)
        }
        if let row = try context.fetch(FetchDescriptor<DailyPickRecord>()).first,
           let day = DayKey(row.day), let origin = TermOrigin(rawValue: row.origin) {
            records.dailyPick = DailyPick(day: day, termID: row.termID, origin: origin, isResolved: row.isResolved)
        }
        for row in try context.fetch(FetchDescriptor<ArticleRecord>()) {
            if row.isRead { records.readArticles.insert(row.articleID) }
            if row.isFavorite { records.favorites.insert(row.articleID) }
        }
        return records
    }

    private func changeTerm(_ termID: String, _ body: (inout Records) -> Void) throws {
        try change(body) { next, context in
            let stored = next.storedTerm(termID)
            let rows = FetchDescriptor<TermRecord>(predicate: #Predicate<TermRecord> { $0.termID == termID })
            if let row = try context.fetch(rows).first {
                row.status = stored.status
                row.stage = stored.stage
                row.due = stored.due
                row.lastReviewed = stored.lastReviewed
            } else {
                context.insert(TermRecord(
                    termID: termID, status: stored.status, stage: stored.stage,
                    due: stored.due, lastReviewed: stored.lastReviewed))
            }
        }
    }

    private func changeArticle(_ articleID: String, _ body: (inout Records) -> Void) throws {
        try change(body) { next, context in
            let isRead = next.readArticles.contains(articleID)
            let isFavorite = next.favorites.contains(articleID)
            let rows = FetchDescriptor<ArticleRecord>(predicate: #Predicate<ArticleRecord> { $0.articleID == articleID })
            if let row = try context.fetch(rows).first {
                row.isRead = isRead
                row.isFavorite = isFavorite
            } else {
                context.insert(ArticleRecord(articleID: articleID, isRead: isRead, isFavorite: isFavorite))
            }
        }
    }

    /// 保存できた後にだけ `records` を変える。
    /// 変更ごとに新しい `ModelContext` を使い、失敗した変更を次の保存に残さない。
    private func change(
        _ body: (inout Records) -> Void, write: (Records, ModelContext) throws -> Void
    ) throws {
        var next = records
        body(&next)
        guard next != records else { return }
        let context = ModelContext(container)
        try write(next, context)
        try context.save()
        records = next
    }
}
