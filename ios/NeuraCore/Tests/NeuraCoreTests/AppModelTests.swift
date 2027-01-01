import Foundation
import NeuraCore
import Testing

/// 2026-12-23 12:00 JST。
private let noon = try! Date("2026-12-23T03:00:00Z", strategy: .iso8601)
private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
private let today = DayKey("2026-12-23")!

private struct TermSpec {
    let id: String
    var origin = TermOrigin.base
    var order: Int?
    var related: [String] = []
}

private let rag = TermSpec(id: "RAG", order: 1)
private let ros = TermSpec(id: "ROS", order: 2)
private let moe = TermSpec(id: "MoE", origin: .article)

private func terms(_ specs: [TermSpec]) throws -> Data {
    let terms = specs.map { spec in
        var term: [String: Any] = [
            "id": spec.id, "name": spec.id, "field": "分野", "kind": "term", "origin": spec.origin.rawValue,
            "short": "一言", "detail": "詳しい説明", "sources": [Any](), "added_at": "2026-12-23",
            "related_ids": spec.related,
        ]
        term["order"] = spec.order
        return term
    }
    return try JSONSerialization.data(withJSONObject: ["schema_version": 1, "terms": terms])
}

private func digest(_ day: String, _ urls: [String]) throws -> Data {
    let articles: [[String: Any]] = urls.map {
        ["url": $0, "title_ja": "RAG の記事", "summary_ja": "要約", "importance": 3, "source": "test"]
    }
    return try JSONSerialization.data(withJSONObject: ["date": day, "time": "19:00", "articles": articles])
}

/// 時計、サーバー、記録を差し替えたアプリ1つ分。
@MainActor private final class Fixture {
    var now = noon
    var timeZone = tokyo
    let client = FakeClient([:])
    let records: InMemoryRecordStore
    let directory: URL
    private(set) var model: AppModel!

    init(_ directory: URL, records: InMemoryRecordStore) {
        self.directory = directory
        self.records = records
        relaunch()
    }

    /// 端末内の保存と記録を残して、開き直す。
    func relaunch() {
        let store = ContentStore(directory: directory)
        model = AppModel(
            records: records, store: store,
            sync: ContentSync(store: store, client: client, baseURL: URL(string: "https://example.com/data/")!),
            scheduleFile: TermScheduleFile(directory: directory),
            deviceTimeZone: { [unowned self] in timeZone }, now: { [unowned self] in now })
    }

    /// 1件の配信と `specs` の用語を返すサーバーにする。
    func serve(_ specs: [TermSpec], days: [String] = ["2026-12-23"]) async throws {
        await client.set("index.json", .ok(indexData(days.map { "\($0)_19" }), etag: "index"))
        await client.set("terms.json", .ok(try terms(specs), etag: "terms"))
        for day in days {
            await client.set("\(day)_19.json", .ok(try digest(day, ["https://example.com/\(day)"]), etag: day))
        }
    }

    /// すべて「変更なし」を返すサーバーにする。
    func serveUnchanged(days: [String] = ["2026-12-23"]) async {
        for name in ["index", "terms"] + days.map({ "\($0)_19" }) { await client.set("\(name).json", .status(304)) }
    }

    func advance(days: Double = 0, minutes: Double = 0) {
        now += days * 86_400 + minutes * 60
    }

    func indexRequests() async -> Int {
        await client.names.count { $0 == "index.json" }
    }
}

@MainActor private func withApp(
    _ specs: [TermSpec] = [rag, ros, moe], records: InMemoryRecordStore? = nil,
    _ body: @MainActor (Fixture) async throws -> Void
) async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("neura-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let app = Fixture(directory, records: records ?? InMemoryRecordStore())
    try await app.serve(specs)
    try await body(app)
}

@MainActor @Suite struct AppModelTests {
    // MARK: - 内容の読み込みと更新

    @Test func refreshLoadsContent() async throws {
        try await withApp { app in
            #expect(!app.model.hasContent)
            await app.model.refresh(force: false)
            #expect(app.model.hasContent)
            #expect(app.model.library.articles.count == 1)
            #expect(app.model.terms.map(\.id) == ["RAG", "ROS", "MoE"])
            #expect(app.model.matcher.terms(in: app.model.library.articles[0].article).map(\.id) == ["RAG"])
            #expect(app.model.lastUpdated == noon)
            #expect(!app.model.lastUpdateFailed)
            #expect(app.model.updateFailureText == nil)
            #expect(!app.model.isUpdating)
        }
    }

    /// 画面が、内容から計算した結果を作り直す合図。
    @Test func contentVersionChangesOnlyWithTheContent() async throws {
        try await withApp { app in
            let initial = app.model.contentVersion
            await app.model.refresh(force: false)
            let loaded = app.model.contentVersion
            #expect(loaded != initial)
            await app.serveUnchanged()
            await app.model.refresh(force: true)
            app.model.markRead("a")
            app.model.dayChanged()
            #expect(app.model.contentVersion == loaded)
        }
    }

    @Test func lastUpdatedTextUsesTheDeviceTimeZone() async throws {
        try await withApp { app in
            #expect(app.model.lastUpdatedText == nil)
            await app.model.refresh(force: false)
            #expect(app.model.lastUpdatedText == "12月23日(水) 12:00")
            app.timeZone = .gmt
            #expect(app.model.lastUpdatedText == "12月23日(水) 3:00")
        }
    }

    @Test func storedContentIsAvailableOffline() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.advance(minutes: 60)
            app.relaunch()
            for name in ["index", "terms", "2026-12-23_19"] { await app.client.set("\(name).json", .status(500)) }
            await app.model.load()
            #expect(app.model.terms.count == 3)
            #expect(app.model.lastUpdated == noon)
            #expect(!app.model.lastUpdateFailed)
            await app.model.refresh(force: false)
            #expect(app.model.lastUpdateFailed)
            #expect(app.model.updateFailureText == "更新できませんでした")
            #expect(app.model.hasContent)
            #expect(app.model.lastUpdated == noon)
        }
    }

    @Test func firstLaunchOfflineFailsWithoutContent() async throws {
        try await withApp { app in
            for name in ["index", "terms"] { await app.client.set("\(name).json", .status(500)) }
            await app.model.load()
            await app.model.refresh(force: false)
            #expect(!app.model.hasContent)
            #expect(app.model.lastUpdateFailed)
            #expect(app.model.lastUpdated == nil)
            // 失敗の後に成功したら、表示を戻す
            try await app.serve([rag])
            await app.model.refresh(force: true)
            #expect(app.model.hasContent)
            #expect(!app.model.lastUpdateFailed)
        }
    }

    @Test func unchangedContentStillUpdatesTheTime() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            await app.serveUnchanged()
            app.advance(minutes: 60)
            await app.model.refresh(force: false)
            #expect(app.model.lastUpdated == app.now)
            #expect(!app.model.lastUpdateFailed)
            // 読み込み前に更新だけを呼んでも、保存済みの内容が出る
            app.relaunch()
            await app.model.refresh(force: false)
            #expect(app.model.terms.count == 3)
        }
    }

    @Test func refreshSkipsWithinFifteenMinutesUnlessForced() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.advance(minutes: 14)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 1)
            await app.model.refresh(force: true)
            #expect(await app.indexRequests() == 2)
            app.advance(minutes: 14)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 2)
            app.advance(minutes: 1)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 3)
            // 時計が戻ったら、間隔を数えられないので更新する
            app.advance(days: -1)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 4)
        }
    }

    @Test func failedRefreshIsRetriedAfterOneMinute() async throws {
        try await withApp { app in
            await app.client.set("index.json", .status(500))
            await app.model.refresh(force: false)
            app.advance(minutes: 0.9)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 1)
            await app.model.refresh(force: true)
            #expect(await app.indexRequests() == 2)
            app.advance(minutes: 1)
            try await app.serve([rag])
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 3)
            #expect(app.model.hasContent)
            // 成功した後は、また15分待つ
            app.advance(minutes: 14)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 3)
        }
    }

    /// 一覧を取得できていれば、一部の失敗では待ち時間を短くしない。
    @Test func partialFailureWaitsFifteenMinutes() async throws {
        try await withApp { app in
            await app.client.set("2026-12-23_19.json", .status(500))
            await app.model.refresh(force: false)
            #expect(app.model.lastUpdateFailed)
            #expect(app.model.updateFailureText == "更新できなかった内容があります")
            #expect(!app.model.termsFailed)
            app.advance(minutes: 14)
            await app.model.refresh(force: false)
            #expect(await app.indexRequests() == 1)
        }
    }

    @Test func unpublishedTermsShowNoUpdateError() async throws {
        try await withApp { app in
            await app.client.set("terms.json", .status(404))
            await app.model.refresh(force: false)
            #expect(!app.model.lastUpdateFailed)
            #expect(!app.model.termsFailed)
            #expect(app.model.hasContent)
            #expect(app.model.todayPick == nil)
        }
    }

    @Test func failedTermsAreToldApartFromUnpublishedOnes() async throws {
        try await withApp { app in
            await app.client.set("terms.json", .status(500))
            await app.model.refresh(force: false)
            #expect(app.model.termsFailed)
            #expect(app.model.terms.isEmpty && app.model.hasContent)
            #expect(app.model.updateFailureText == "更新できなかった内容があります")
            try await app.serve([rag])
            await app.model.refresh(force: true)
            #expect(!app.model.termsFailed)
        }
    }

    /// 最初の取得では、すべて届くのを待たずに出す。
    @Test(.timeLimit(.minutes(1))) func contentAppearsBeforeTheUpdateEnds() async throws {
        try await withApp { app in
            let days = (1...12).map { today.adding(days: -$0).description }
            try await app.serve([rag], days: days)
            let last = try #require(days.last)
            await app.client.hold("\(last)_19.json")
            let updating = Task { await app.model.refresh(force: false) }
            while !app.model.hasContent { try await Task.sleep(for: .milliseconds(5)) }
            #expect(app.model.isUpdating)
            #expect(app.model.library.articles.count >= 5)
            #expect(app.model.todaysArticles?.day == today.adding(days: -1))
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.lastUpdated == noon)
            #expect(!app.model.lastUpdateFailed)
            let version = app.model.contentVersion

            await app.client.release()
            await updating.value
            #expect(app.model.library.articles.count == 12)
            // 途中で出した分は並びを変えず、読み直すのは終わりの1回だけ
            #expect(app.model.library.articles.map(\.deliveredOn.description) == days)
            #expect(app.model.contentVersion == version + 1)
        }
    }

    @Test func checkingAllFetchesCorrectionsOfOldArticles() async throws {
        try await withApp { app in
            let days = ["2026-12-23", "2026-12-01"]
            try await app.serve([rag], days: days)
            await app.model.refresh(force: false)
            await app.client.set("2026-12-01_19.json", .ok(try digest("2026-12-01", ["https://example.com/new"])))
            await app.model.refresh(force: true)
            #expect(app.model.library.article(id: "https://example.com/new") == nil)
            await app.model.refresh(force: true, checksAll: true)
            #expect(app.model.library.article(id: "https://example.com/new") != nil)
        }
    }

    @Test func everyUpdateHasItsOwnNumber() async throws {
        try await withApp { app in
            let initial = app.model.updateCount
            await app.model.refresh(force: false)
            await app.model.refresh(force: false)
            #expect(app.model.updateCount == initial + 1)
            await app.model.refresh(force: true)
            #expect(app.model.updateCount == initial + 2)
        }
    }

    @Test func repeatedTermIDsKeepTheFirst() async throws {
        let repeated = TermSpec(id: "RAG", origin: .article, related: ["ROS"])
        try await withApp([rag, ros, repeated]) { app in
            await app.model.refresh(force: false)
            #expect(app.model.terms.map(\.id) == ["RAG", "ROS"])
            #expect(app.model.term(id: "RAG")?.origin == .base)
            #expect(app.model.glossary.sections(matching: "").flatMap(\.terms).map(\.id) == ["RAG", "ROS"])
            #expect(app.model.matcher.terms(in: app.model.library.articles[0].article).map(\.id) == ["RAG"])
        }
    }

    @Test func refreshContinuesWhenTheViewCancels() async throws {
        try await withApp { app in
            await app.client.hold("index.json")
            let view = Task { await app.model.refresh(force: false) }
            await app.client.waitForRequest()
            #expect(app.model.isUpdating)
            view.cancel()
            // 更新中の呼び出しは、新しく始めずに待つ
            let other = Task { await app.model.refresh(force: true) }
            await Task.yield()
            await app.client.release()
            await view.value
            await other.value
            #expect(app.model.terms.count == 3)
            #expect(await app.indexRequests() == 1)
            #expect(!app.model.isUpdating)
        }
    }

    // MARK: - 今日の用語

    @Test func learningTodaysTermStartsReviewTomorrow() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.todayPick?.isResolved == false)
            #expect(app.model.status(of: "RAG") == .unlearned)
            app.model.learnToday()
            #expect(app.model.todayPick?.isResolved == true)
            #expect(app.model.status(of: "RAG") == .reviewing)
            #expect(app.model.reviewQueue.isEmpty)
            #expect(app.model.nextReviewDay == today.adding(days: 1))
            #expect(app.records.dailyPick
                == DailyPick(day: today, termID: "RAG", origin: .base, isResolved: true))
            // 決めた後に、もう一方のボタンの処理が来ても変えない
            app.model.knowToday()
            #expect(app.model.status(of: "RAG") == .reviewing)
        }
    }

    @Test func knownTodaysTermIsNotReviewed() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.knowToday()
            #expect(app.model.todayPick?.isResolved == true)
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.status(of: "RAG") == .known)
            #expect(app.model.nextReviewDay == nil)
        }
    }

    @Test func glossaryActionsResolveOnlyTodaysTerm() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.addToReview("ROS")
            #expect(app.model.todayPick?.isResolved == false)
            app.model.addToReview("RAG")
            #expect(app.model.todayPick?.isResolved == true)
            app.model.removeFromReview("RAG")
            #expect(app.model.status(of: "RAG") == .unlearned)
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.todayPick?.isResolved == true)
        }
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.markKnown("RAG")
            #expect(app.model.todayPick?.isResolved == true)
        }
    }

    @Test func collectedCountIgnoresTermsGoneFromTheGlossary() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            #expect(app.model.collectedCount == 0)
            app.model.addToReview("RAG")
            app.model.markKnown("ROS")
            #expect(app.model.collectedCount == 2)
            await app.client.set("terms.json", .ok(try terms([ros, moe]), etag: "terms2"))
            app.advance(minutes: 16)
            await app.model.refresh(force: false)
            #expect(app.model.term(id: "RAG") == nil)
            #expect(app.model.collectedCount == 1)
        }
    }

    @Test func collectedTermsFeedTheShelfAndTheReviewRow() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            let total = app.model.terms.count
            // テストの用語の分野は、どれも知らない名前
            #expect(app.model.fieldProgress(.basics).collected == 0 && app.model.fieldProgress(.basics).total == total)
            #expect(app.model.showcaseTerm == nil && app.model.upcomingReviewTerms.isEmpty)
            app.model.addToReview("RAG")
            #expect(app.model.fieldProgress(.basics).collected == 1)
            #expect(app.model.fieldProgress(.data).total == 0)
            #expect(app.model.showcaseTerm?.id == "RAG")
            #expect(app.model.upcomingReviewTerms.map(\.id) == ["RAG"])
            #expect(app.model.reviewedToday.isEmpty)
            app.model.answer(.remembered, for: "RAG")
            #expect(app.model.reviewedToday.map(\.id) == ["RAG"])
        }
    }

    @Test func termsAreFoundByID() async throws {
        let specs = [TermSpec(id: "RAG", order: 1, related: ["MoE", "消えた用語", "RAG", "ROS", "MoE"]), ros, moe]
        try await withApp(specs) { app in
            #expect(app.model.term(id: "RAG") == nil)
            await app.model.refresh(force: false)
            let term = try #require(app.model.term(id: "RAG"))
            #expect(app.model.term(id: "消えた用語") == nil)
            // 関連する用語は、データの順。ない用語、自分、重複は除く
            #expect(app.model.relatedTerms(to: term).map(\.id) == ["MoE", "ROS"])
            #expect(app.model.glossary.sections(matching: "").flatMap(\.terms).map(\.id) == ["RAG", "ROS", "MoE"])
        }
    }

    @Test func nextReviewTextFollowsTheSchedule() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            #expect(app.model.nextReviewText(of: "RAG") == nil)
            app.model.addToReview("RAG")
            #expect(app.model.nextReviewText(of: "RAG") == "12月24日(木)")
            // 期限を過ぎて残っている間は、今日出る
            app.advance(days: 3)
            app.model.dayChanged()
            #expect(app.model.nextReviewText(of: "RAG") == "今日")
            app.model.answer(.remembered, for: "RAG")
            #expect(app.model.nextReviewText(of: "RAG") == "12月29日(火)")
            app.model.removeFromReview("RAG")
            #expect(app.model.nextReviewText(of: "RAG") == nil)
        }
    }

    /// 上限の20語に入らなかった用語は、翌日以降に出る。
    @Test func nextReviewOverTheDailyLimitIsTomorrow() async throws {
        let specs = (10...30).map { TermSpec(id: "T\($0)") }
        try await withApp(specs) { app in
            await app.model.refresh(force: false)
            for spec in specs { app.model.addToReview(spec.id) }
            app.advance(days: 1)
            app.model.dayChanged()
            #expect(app.model.nextReviewText(of: "T29") == "今日")
            #expect(app.model.nextReviewText(of: "T30") == "12月25日(金)")
        }
    }

    @Test func dayChangeUpdatesPickAndQueue() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.learnToday()
            app.advance(days: 1)
            app.model.dayChanged()
            // 前回が基礎リストなので、記事の用語
            #expect(app.model.todayPick?.term.id == "MoE")
            #expect(app.model.todayPick?.isResolved == false)
            #expect(app.model.reviewQueue.map(\.id) == ["RAG"])
            // 押さずに日付が変わったら、同じ用語
            app.advance(days: 1)
            app.model.dayChanged()
            #expect(app.model.todayPick?.term.id == "MoE")
            #expect(app.records.dailyPick?.day == today.adding(days: 2))
        }
    }

    /// 毎日開いても、押さなければ4日目に変わる。
    @Test func unansweredPickChangesOnTheFourthDay() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            var shown: [String?] = []
            for _ in 0..<7 {
                shown.append(app.model.todayPick?.term.id)
                app.advance(days: 1)
                app.relaunch()
                await app.model.load()
            }
            #expect(shown == ["RAG", "RAG", "RAG", "MoE", "MoE", "MoE", "ROS"])
        }
    }

    /// 開かない間の通知と、次に開いた日の画面が、同じ用語になる。
    @Test func openingAfterDaysAwayShowsTheTermOfTheNotice() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            let notice = try #require(app.model.upcomingTerms)
            #expect(notice.name(on: today.adding(days: 4)) == "MoE")
            // 開かない間に、先に選ばれるはずの用語が加わる
            try await app.serve([rag, ros, moe, TermSpec(id: "AAA", origin: .article)])
            app.advance(days: 4)
            app.relaunch()
            // 画面は、内容を読み込む前に日付を確かめる
            app.model.dayChanged()
            await app.model.load()
            #expect(app.model.todayPick?.term.id == "MoE")
            await app.model.refresh(force: true)
            #expect(app.model.terms.count == 4)
            #expect(app.model.todayPick?.term.id == "MoE")
            #expect(app.model.upcomingTerms?.name(on: today.adding(days: 6)) == "ROS")
            #expect(app.model.upcomingTerms?.name(on: today.adding(days: 9)) == "AAA")
        }
    }

    @Test func answeringUpdatesTheNoticeOfTomorrow() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            let tomorrow = today.adding(days: 1)
            #expect(app.model.upcomingTerms?.name(on: tomorrow) == "RAG")
            app.model.learnToday()
            #expect(app.model.upcomingTerms?.name(on: today) == "RAG")
            #expect(app.model.upcomingTerms?.name(on: tomorrow) == "MoE")
            // 予定の用語を用語集で覚えたら、予定から外す
            app.model.markKnown("MoE")
            #expect(app.model.upcomingTerms?.name(on: tomorrow) == "ROS")
        }
    }

    /// 予定のファイルが壊れても、今日の用語と復習の記録は変わらない。
    @Test func brokenScheduleDoesNotTouchRecords() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.addToReview("ROS")
            let reviews = app.records.reviewStates
            try Data("壊れた".utf8).write(to: app.directory.appendingPathComponent("TermSchedule.json"))
            app.relaunch()
            await app.model.load()
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.records.reviewStates == reviews)
            #expect(app.model.upcomingTerms?.name(on: today.adding(days: 1)) == "MoE")
        }
    }

    /// 前の版で押さずに残っていた用語は、上げた後に次へ進み、すぐには戻らない。
    @Test func termLeftByAnEarlierVersionMovesOn() async throws {
        let records = InMemoryRecordStore()
        try records.setDailyPick(
            DailyPick(day: today.adding(days: -1), termID: "RAG", origin: .base, isResolved: false))
        try await withApp(records: records) { app in
            await app.model.refresh(force: false)
            #expect(app.model.todayPick?.term.id == "MoE")
            #expect(app.model.upcomingTerms?.name(on: today.adding(days: 2)) == "MoE")
            #expect(app.model.upcomingTerms?.name(on: today.adding(days: 3)) == "ROS")
        }
    }

    @Test func contentUpdateDoesNotChangeTodaysPick() async throws {
        try await withApp([ros]) { app in
            await app.model.refresh(force: false)
            #expect(app.model.todayPick?.term.id == "ROS")
            try await app.serve([rag, ros, moe])
            await app.model.refresh(force: true)
            #expect(app.model.terms.count == 3)
            #expect(app.model.todayPick?.term.id == "ROS")
            app.model.learnToday()
            app.relaunch()
            await app.model.load()
            #expect(app.model.todayPick?.term.id == "ROS")
            #expect(app.model.todayPick?.isResolved == true)
        }
    }

    @Test func todaysTermMissingFromTheGlossaryIsNotShown() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            try await app.serve([ros])
            await app.model.refresh(force: true)
            #expect(app.model.todayPick == nil)
            app.model.learnToday()
            app.model.knowToday()
            #expect(app.records.statuses.isEmpty)
            // 戻れば、同じ用語をまた出す
            try await app.serve([rag, ros])
            await app.model.refresh(force: true)
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.todayPick?.isResolved == false)
        }
    }

    @Test func laterUpdatePicksATermWhenNoneExisted() async throws {
        try await withApp([]) { app in
            await app.model.load()
            await app.model.refresh(force: false)
            #expect(app.model.todayPick == nil)
            #expect(app.records.dailyPick == nil)
            app.model.learnToday()
            #expect(app.records.statuses.isEmpty)
            try await app.serve([rag])
            await app.model.refresh(force: true)
            #expect(app.model.todayPick?.term.id == "RAG")
        }
    }

    @Test func pickUsesTheDeviceDayAndArticlesUseTheJapaneseDay() async throws {
        try await withApp { app in
            // 日本では 12月23日 12:00、ホノルルでは 12月22日 17:00
            app.timeZone = TimeZone(identifier: "Pacific/Honolulu")!
            await app.model.refresh(force: false)
            #expect(app.records.dailyPick?.day == DayKey("2026-12-22"))
            #expect(app.model.todayJST == today)
            #expect(app.model.todaysArticles?.day == today)
            #expect(app.model.todaysArticles?.isToday == true)
            app.model.learnToday()
            #expect(app.model.nextReviewDay == today)
        }
    }

    @Test func articlesOfAnEarlierDayAreNotToday() async throws {
        try await withApp { app in
            #expect(app.model.todaysArticles == nil)
            await app.model.refresh(force: false)
            #expect(app.model.todaysArticles?.articles.count == 1)
            app.advance(days: 1)
            app.model.dayChanged()
            #expect(app.model.todaysArticles?.isToday == false)
            #expect(app.model.todaysArticles?.day == today)
        }
    }

    // MARK: - 復習

    @Test func answeringRemovesTheTermFromTheQueue() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.addToReview("RAG")
            app.model.addToReview("ROS")
            app.advance(days: 1)
            app.model.dayChanged()
            #expect(app.model.reviewQueue.map(\.id) == ["RAG", "ROS"])
            app.model.answer(.remembered, for: "RAG")
            #expect(app.records.reviewStates["RAG"]?.stage == 1)
            #expect(app.model.reviewQueue.map(\.id) == ["ROS"])
            // 途中で閉じても、続きから始められる
            app.relaunch()
            await app.model.load()
            #expect(app.model.reviewQueue.map(\.id) == ["ROS"])
            app.model.answer(.forgot, for: "ROS")
            #expect(app.model.reviewQueue.isEmpty)
            #expect(app.model.nextReviewDay == today.adding(days: 2))
        }
    }

    @Test func contentReplacementDoesNotTouchRecords() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.model.learnToday()
            app.advance(days: 1)
            app.model.dayChanged()
            app.model.answer(.remembered, for: "RAG")
            let before = app.records.reviewStates
            app.advance(days: 3)

            try await app.serve([ros, moe])
            await app.model.refresh(force: true)
            #expect(app.model.reviewQueue.isEmpty)
            #expect(app.model.nextReviewDay == nil)
            #expect(app.records.reviewStates == before)

            try await app.serve([rag, ros, moe])
            await app.model.refresh(force: true)
            #expect(app.model.reviewQueue.map(\.id) == ["RAG"])
            #expect(app.records.reviewStates == before)
        }
    }

    // MARK: - 記事の記録と保存の失敗

    @Test func readAndFavoriteAreRecorded() async throws {
        try await withApp { app in
            app.model.markRead("a")
            app.model.toggleFavorite("a")
            app.model.toggleFavorite("b")
            app.model.toggleFavorite("b")
            #expect(app.model.readArticles == ["a"])
            #expect(app.model.favorites == ["a"])
            #expect(app.records.readArticles == ["a"])
            #expect(app.records.favorites == ["a"])
        }
    }

    /// 既読の記事を開くたびに、保存し直さない。
    @Test func openingAReadArticleAgainSavesNothing() async throws {
        try await withApp { app in
            app.model.markRead("a")
            app.records.saveError = CocoaError(.fileWriteOutOfSpace)
            app.model.markRead("a")
            #expect(app.model.errorMessage == nil)
            app.model.markRead("b")
            #expect(app.model.errorMessage != nil)
        }
    }

    @Test func failedSaveShowsAnErrorAndKeepsTheState() async throws {
        try await withApp { app in
            await app.model.refresh(force: false)
            app.records.saveError = CocoaError(.fileWriteOutOfSpace)
            app.model.learnToday()
            #expect(app.model.errorMessage != nil)
            #expect(app.model.status(of: "RAG") == .unlearned)
            #expect(app.model.todayPick?.isResolved == false)
            app.model.toggleFavorite("a")
            #expect(app.model.favorites.isEmpty)
            // 今日の用語を保存できなくても、画面には出す。同じ用語をまた選ぶので、知らせない
            app.model.errorMessage = nil
            app.advance(days: 1)
            app.model.dayChanged()
            #expect(app.model.todayPick?.term.id == "RAG")
            #expect(app.model.errorMessage == nil)

            app.records.saveError = nil
            app.model.learnToday()
            #expect(app.model.errorMessage == nil)
            #expect(app.model.todayPick?.isResolved == true)
            #expect(app.records.dailyPick?.day == today.adding(days: 1))
        }
    }
}
