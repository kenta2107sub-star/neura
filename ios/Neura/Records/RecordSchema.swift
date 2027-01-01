import Foundation
import Observation
import SwiftData

/// 個人の記録の保存形式。
///
/// アプリを入れた後は、この版を書き換えない。項目を変えるときは `RecordSchemaV2` を作り、
/// `RecordMigrationPlan` に移し方を加える。
enum RecordSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [TermRecord.self, DailyPickRecord.self, ArticleRecord.self]
    }

    /// 用語1件の学習の記録。値の意味は `StoredTerm` と同じ。
    @Model
    final class TermRecord {
        @Attribute(.unique) var termID: String
        var status: String
        var stage: Int
        var due: String?
        var lastReviewed: String?

        init(termID: String, status: String, stage: Int, due: String?, lastReviewed: String?) {
            self.termID = termID
            self.status = status
            self.stage = stage
            self.due = due
            self.lastReviewed = lastReviewed
        }
    }

    /// 今日の用語。1行だけを持つ。
    @Model
    final class DailyPickRecord {
        var day: String
        var termID: String
        var origin: String
        var isResolved: Bool

        init(day: String, termID: String, origin: String, isResolved: Bool) {
            self.day = day
            self.termID = termID
            self.origin = origin
            self.isResolved = isResolved
        }
    }

    /// 記事1件の既読とお気に入り。
    @Model
    final class ArticleRecord {
        @Attribute(.unique) var articleID: String
        var isRead: Bool
        var isFavorite: Bool

        init(articleID: String, isRead: Bool, isFavorite: Bool) {
            self.articleID = articleID
            self.isRead = isRead
            self.isFavorite = isFavorite
        }
    }
}

enum RecordMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [RecordSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
