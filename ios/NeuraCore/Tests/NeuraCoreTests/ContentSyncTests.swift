import Foundation
import Testing
@testable import NeuraCore

// MARK: - 取得する対象

private func entry(_ file: String, _ date: String? = nil) -> DigestEntry {
    DigestEntry(file: file, date: DayKey(date ?? String(file.prefix(10)))!, time: "19:00", count: 1)
}

@Test func plansMissingNewestFirstPlusLastThreeDays() {
    let index = [
        "2026-12-19_19", "2026-12-23_19", "2026-12-20_19", "2026-12-21_13", "2026-12-18_19",
        "2026-12-22_19", "2026-12-21_19", "2026-12-23_19",
    ].map { entry($0) }
    let cached: Set = ["2026-12-23_19", "2026-12-22_19", "2026-12-21_19", "2026-12-20_19", "2026-12-19_19"]
    #expect(SyncPlanner.files(index: index, cached: cached, todayJST: DayKey("2026-12-23")!) == [
        "2026-12-23_19", "2026-12-22_19", "2026-12-21_19", "2026-12-21_13", "2026-12-18_19",
    ])
}

@Test func planSkipsUnsafeFileNames() {
    let index = ["../x", "2026-12-23_19.json", "a", "2026-12-23_19"].map { entry($0, "2026-12-23") }
    #expect(SyncPlanner.files(index: index, cached: [], todayJST: DayKey("2026-12-23")!) == ["2026-12-23_19"])
}

@Test func planChecksEveryStoredDigestWhenAsked() {
    let index = ["2026-12-23_19", "2026-11-01_19", "2026-10-01_19"].map { entry($0) }
    // 一覧から消えても、端末にある配信は確かめる
    let cached: Set = ["2026-11-01_19", "2026-09-01_19"]
    let today = DayKey("2026-12-23")!
    #expect(SyncPlanner.files(index: index, cached: cached, todayJST: today, checksAll: true) == [
        "2026-12-23_19", "2026-11-01_19", "2026-10-01_19", "2026-09-01_19",
    ])
}

// MARK: - 更新

/// 2026-12-23 09:00 JST。
private let now = date("2026-12-23T00:00:00Z")
private let base = URL(string: "https://example.com/data/")!
private let three = ["2026-12-23_19", "2026-12-22_19", "2026-12-10_19"]

private func date(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

/// 3件の配信と用語を返すサーバー。
private func server(_ files: [String] = three) -> FakeClient {
    var responses: [String: FakeClient.Response] = [
        "index.json": .ok(indexData(files), etag: "index-1"),
        "terms.json": .ok(termsData(["RAG"]), etag: "terms-1"),
    ]
    for file in files {
        responses["\(file).json"] = .ok(digestData(String(file.prefix(10))), etag: "\(file)-1")
    }
    return FakeClient(responses)
}

private func sync(
    _ store: ContentStore, _ client: FakeClient, publishInterval: Duration = .seconds(3)
) -> ContentSync {
    ContentSync(store: store, client: client, baseURL: base, publishInterval: publishInterval)
}

/// 2026-12-10 から前の `count` 日分。新しい順。
private func oldFiles(_ count: Int) -> [String] {
    (0..<count).map { "\(DayKey("2026-12-10")!.adding(days: -$0))_19" }
}

@Test func firstRunDownloadsEverything() async throws {
    try await withStore { store, _ in
        let client = server()
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 5, failed: 0, indexFailed: false, termsFailed: false))
        #expect(store.digestFiles() == Set(three))
        #expect(store.terms().map(\.name) == ["RAG"])
        #expect(store.lastUpdated == now)
        #expect(await client.urls.first == URL(string: "https://example.com/data/index.json"))
        #expect(await client.urls.count == 5)
        #expect(await client.sentETags.allSatisfy { $0.value == nil })
    }
}

@Test func rejectsUnsafeFileNames() async throws {
    try await withStore { store, directory in
        let client = server(["2026-12-23_19"])
        await client.set("index.json", .ok(indexData(["../x", "2026-12-23_19", "..%2Fx"], day: "2026-12-23")))
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 3, failed: 0, indexFailed: false, termsFailed: false))
        #expect(await client.names.sorted() == ["2026-12-23_19.json", "index.json", "terms.json"])
        let outside = directory.appendingPathComponent("x.json")
        #expect(!FileManager.default.fileExists(atPath: outside.path))
    }
}

@Test func partialFailureKeepsOthersAndRetriesOnlyMissing() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.set("2026-12-10_19.json", .status(429))
        let first = await sync(store, client).run(now: now)
        #expect(first == SyncResult(updated: 4, failed: 1, indexFailed: false, termsFailed: false))
        #expect(store.digests().map(\.date.description) == ["2026-12-22", "2026-12-23"])

        let again = server()
        _ = await sync(store, again).run(now: now)
        // 直近3日分（23、22）と、端末にない1件だけを配信として要求する
        #expect(await again.names.sorted() == [
            "2026-12-10_19.json", "2026-12-22_19.json", "2026-12-23_19.json", "index.json", "terms.json",
        ])
        #expect(store.digestFiles() == Set(three))

        // すべて揃った後は、古い配信を要求しない
        let third = server()
        _ = await sync(store, third).run(now: now)
        #expect(await third.names.sorted() == [
            "2026-12-22_19.json", "2026-12-23_19.json", "index.json", "terms.json",
        ])
    }
}

@Test func stopsStartingRequestsAfter429() async throws {
    try await withStore { store, _ in
        let files = (1...20).map { String(format: "2026-11-%02d_19", $0) }
        let client = server(files)
        await client.set("terms.json", .status(429))
        await client.setDelay(.milliseconds(200))
        await client.setDelay(.zero, for: "terms.json")
        let result = await sync(store, client).run(now: now)
        // 429 の前に始めた分（最大4件）より後は要求しない
        let requested = await client.names.count
        #expect(requested == 5)
        #expect(result == SyncResult(updated: 4, failed: 18, indexFailed: false, termsFailed: true))
    }
}

@Test func nothingElseIsRequestedAfter429OnTheIndex() async throws {
    try await withStore { store, _ in
        _ = await sync(store, server()).run(now: now)
        let client = server()
        await client.set("index.json", .status(429))
        let result = await sync(store, client).run(now: now.addingTimeInterval(60))
        #expect(await client.names == ["index.json"])
        // 一覧、用語、直近の2件
        #expect(result == SyncResult(updated: 0, failed: 4, indexFailed: true, termsFailed: true))
        #expect(store.lastUpdated == now)
    }
}

@Test func failedIndexStillUsesTheStoredOne() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.set("2026-12-10_19.json", .status(500))
        _ = await sync(store, client).run(now: now)

        let again = server()
        await again.set("index.json", .status(500))
        let result = await sync(store, again).run(now: now.addingTimeInterval(60))
        #expect(result == SyncResult(updated: 4, failed: 1, indexFailed: true, termsFailed: false))
        #expect(store.digestFiles() == Set(three))
        #expect(store.lastUpdated == now)
    }
}

@Test func brokenJSONKeepsOldFile() async throws {
    try await withStore { store, _ in
        _ = await sync(store, server()).run(now: now)
        let client = server()
        await client.set("index.json", .ok(Data("{".utf8), etag: "index-2"))
        await client.set("terms.json", .ok(Data("<html>".utf8), etag: "terms-2"))
        await client.set("2026-12-23_19.json", .ok(Data("{".utf8), etag: "x"))
        // 中の日付がファイル名と違う
        await client.set("2026-12-22_19.json", .ok(digestData("2026-12-01"), etag: "y"))
        let result = await sync(store, client).run(now: now.addingTimeInterval(60))
        #expect(result == SyncResult(updated: 0, failed: 4, indexFailed: true, termsFailed: true))
        #expect(store.digests().map(\.date.description) == ["2026-12-10", "2026-12-22", "2026-12-23"])
        #expect(store.terms().map(\.name) == ["RAG"])
        #expect(store.etag(for: "index.json") == "index-1")
        #expect(store.etag(for: "2026-12-23_19") == "2026-12-23_19-1")
        #expect(store.lastUpdated == now)
    }
}

@Test func failedTermsKeepArticlesWorking() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.set("terms.json", .status(500))
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 4, failed: 1, indexFailed: false, termsFailed: true))
        #expect(store.digestFiles() == Set(three))
        #expect(store.terms() == [])
        #expect(store.lastUpdated == now)
    }
}

@Test func notModifiedKeepsFile() async throws {
    try await withStore { store, _ in
        _ = await sync(store, server()).run(now: now)
        let client = server()
        for name in ["index.json", "terms.json", "2026-12-23_19.json", "2026-12-22_19.json"] {
            await client.set(name, .status(304))
        }
        let later = now.addingTimeInterval(60)
        let result = await sync(store, client).run(now: later)
        #expect(result == SyncResult(updated: 0, failed: 0, indexFailed: false, termsFailed: false))
        #expect(await client.sentETags == [
            "index.json": "index-1", "terms.json": "terms-1",
            "2026-12-23_19.json": "2026-12-23_19-1", "2026-12-22_19.json": "2026-12-22_19-1",
        ])
        #expect(store.digestFiles() == Set(three))
        #expect(store.terms().map(\.name) == ["RAG"])
        #expect(store.lastUpdated == later)
    }
}

@Test func brokenStoredFileIsDownloadedAgainWithoutETag() async throws {
    try await withStore { store, directory in
        _ = await sync(store, server()).run(now: now)
        try Data("{".utf8).write(to: directory.appendingPathComponent("digests/2026-12-10_19.json"))
        let client = server()
        _ = await sync(store, client).run(now: now)
        #expect(await client.sentETags["2026-12-10_19.json"] == .some(nil))
        #expect(store.digestFiles() == Set(three))
    }
}

@Test func notModifiedWithoutAStoredFileIsAFailure() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.set("terms.json", .status(304))
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 4, failed: 1, indexFailed: false, termsFailed: true))
    }
}

@Test func offlineReturnsFailureWithoutThrowing() async throws {
    try await withStore { store, _ in
        let client = FakeClient([:])
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 0, failed: 2, indexFailed: true, termsFailed: true))
        #expect(await client.names == ["index.json", "terms.json"])
        #expect(store.lastUpdated == nil)
    }
}

@Test func lastThreeDaysAreCountedInJST() async throws {
    try await withStore { store, _ in
        let files = ["2026-12-22_19", "2026-12-21_19"]
        _ = await sync(store, server(files)).run(now: now)
        let client = server(files)
        // 2026-12-24 00:30 JST。UTC ではまだ23日
        _ = await sync(store, client).run(now: date("2026-12-23T15:30:00Z"))
        #expect(await client.names.sorted() == ["2026-12-22_19.json", "index.json", "terms.json"])
    }
}

@Test func runsAtMostFourRequestsAtOnce() async throws {
    try await withStore { store, _ in
        let client = server((1...20).map { String(format: "2026-11-%02d_19", $0) })
        await client.setDelay(.milliseconds(10))
        let result = await sync(store, client).run(now: now)
        #expect(result.updated == 22)
        #expect(await client.maxActive == 4)
    }
}

@Test func secondRunWaitsForTheFirst() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.setDelay(.milliseconds(500), for: "index.json")
        let syncing = sync(store, client)
        let first = Task { await syncing.run(now: now) }
        await client.waitForRequest()
        let second = await syncing.run(now: now.addingTimeInterval(60))
        #expect(await first.value == second)
        #expect(second.updated == 5)
        #expect(await client.urls.count == 5)
        #expect(store.lastUpdated == now)
        // 終わった後は、もう一度取得する
        _ = await syncing.run(now: now)
        #expect(await client.urls.count > 5)
    }
}

@Test func cancellingStopsNewRequests() async throws {
    try await withStore { store, _ in
        let client = server((1...20).map { String(format: "2026-11-%02d_19", $0) })
        await client.setDelay(.seconds(30), for: nil, except: "index.json")
        let syncing = sync(store, client)
        let task = Task { await syncing.run(now: now) }
        while await client.urls.count < 5 { try await Task.sleep(for: .milliseconds(5)) }
        task.cancel()
        let result = await task.value
        #expect(await client.urls.count == 5)
        #expect(result == SyncResult(updated: 1, failed: 21, indexFailed: false, termsFailed: true))
        #expect(store.digestFiles() == [])
        #expect(store.etag(for: "index.json") == "index-1")
    }
}

@Test func joinerOfACancelledRunGetsAFreshRun() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.hold("terms.json")
        let syncing = sync(store, client)
        let first = Task { await syncing.run(now: now) }
        while await client.urls.count < 5 { try await Task.sleep(for: .milliseconds(5)) }
        let later = now.addingTimeInterval(60)
        let second = Task { await syncing.run(now: later) }
        while await syncing.joined < 1 { try await Task.sleep(for: .milliseconds(5)) }
        first.cancel()
        await client.release()
        _ = await first.value
        let result = await second.value
        #expect(result.failed == 0 && !result.indexFailed && !result.termsFailed)
        #expect(await client.names.filter { $0 == "index.json" }.count == 2)
        #expect(store.lastUpdated == later)
    }
}

// MARK: - 通信できないとき

@Test func stopsStartingRequestsAfterFiveConnectionErrors() async throws {
    try await withStore { store, _ in
        let files = oldFiles(20)
        let client = server(files)
        for file in files { await client.set("\(file).json", nil) }
        await client.setDelay(.milliseconds(200))
        await client.setDelay(.zero, for: "terms.json")
        let result = await sync(store, client).run(now: now)
        // 5件目の失敗までに始めた分だけを要求する
        #expect(await client.names.count == 2 + 8)
        #expect(result == SyncResult(updated: 2, failed: 20, indexFailed: false, termsFailed: false))
    }
}

@Test(arguments: [FakeClient.Response.status(500), .unusable])
func errorsOfSingleFilesDoNotStopTheOthers(response: FakeClient.Response) async throws {
    try await withStore { store, _ in
        let files = oldFiles(20)
        let client = server(files)
        for file in files { await client.set("\(file).json", response) }
        let result = await sync(store, client).run(now: now)
        #expect(await client.names.count == 22)
        #expect(result.failed == 20)
    }
}

@Test func connectionErrorsWithSuccessesBetweenDoNotStop() async throws {
    try await withStore { store, _ in
        let files = oldFiles(20)
        let client = server(files)
        for file in files.prefix(4) + files.suffix(4) { await client.set("\(file).json", nil) }
        let result = await sync(store, client).run(now: now)
        #expect(await client.names.count == 22)
        #expect(result == SyncResult(updated: 14, failed: 8, indexFailed: false, termsFailed: false))
    }
}

// MARK: - すべての配信の確認

@Test func checkingAllUpdatesOnlyChangedDigests() async throws {
    try await withStore { store, _ in
        let files = oldFiles(30)
        _ = await sync(store, server(files)).run(now: now)
        let client = server(files)
        for file in files { await client.set("\(file).json", .status(304)) }
        let corrected = files[25]
        await client.set("\(corrected).json", .ok(digestData(String(corrected.prefix(10))), etag: "corrected"))
        await client.setDelay(.milliseconds(1))
        let result = await sync(store, client).run(now: now, checksAll: true)
        // 一覧、用語、直した配信
        #expect(result == SyncResult(updated: 3, failed: 0, indexFailed: false, termsFailed: false))
        #expect(await client.names.count == 32)
        #expect(await client.maxActive == 4)
        #expect(await client.sentETags["\(corrected).json"] == "\(corrected)-1")
        #expect(store.etag(for: corrected) == "corrected")
        #expect(store.digestFiles() == Set(files))
    }
}

@Test func checkingAllStopsAfter429() async throws {
    try await withStore { store, _ in
        let files = oldFiles(30)
        _ = await sync(store, server(files)).run(now: now)
        let client = server(files)
        await client.set("terms.json", .status(429))
        await client.setDelay(.milliseconds(200))
        await client.setDelay(.zero, for: "terms.json")
        let result = await sync(store, client).run(now: now, checksAll: true)
        #expect(await client.names.count == 5)
        #expect(result.failed == 28)
        #expect(store.digestFiles() == Set(files))
    }
}

// MARK: - 途中の表示

/// 途中の合図のたびに、保存されている配信の数を覚える。
private actor ProgressLog {
    private(set) var digests: [Int] = []
    private(set) var results: [SyncResult] = []

    func add(_ result: SyncResult, _ store: ContentStore) {
        digests.append(store.digestFiles().count)
        results.append(result)
    }
}

@Test(arguments: [(Duration.zero, [5, 30, 55]), (.seconds(60), [5])])
func longSyncReportsProgressInSteps(interval: Duration, expected: [Int]) async throws {
    try await withStore { store, _ in
        let client = server(oldFiles(60))
        // 用語が先に届くようにする
        await client.setDelay(.milliseconds(100))
        await client.setDelay(.zero, for: "terms.json")
        let log = ProgressLog()
        let result = await sync(store, client, publishInterval: interval).run(now: now) { await log.add($0, store) }
        #expect(await log.digests == expected)
        // 一覧、用語、5件の配信
        #expect(await log.results.first == SyncResult(updated: 7))
        #expect(result.updated == 62)
    }
}

@Test(.timeLimit(.minutes(1))) func progressWaitsForTheTerms() async throws {
    try await withStore { store, _ in
        let files = oldFiles(20)
        let client = server(files)
        await client.hold("terms.json")
        await client.hold("\(files[19]).json")
        let log = ProgressLog()
        let syncing = sync(store, client)
        let running = Task { await syncing.run(now: now) { await log.add($0, store) } }
        while store.digestFiles().count < 19 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(await log.digests.isEmpty)
        await client.release("terms.json")
        while await log.digests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        #expect(await log.results == [SyncResult(updated: 21)])
        await client.release()
        _ = await running.value
        #expect(await log.digests == [19])
    }
}

/// 終わったときに読み込むので、短い更新と、内容が変わらない更新では知らせない。
@Test func shortOrUnchangedSyncReportsNoProgress() async throws {
    try await withStore { store, _ in
        let log = ProgressLog()
        let files = oldFiles(5)
        let client = server(files)
        await client.setDelay(.milliseconds(20))
        await client.setDelay(.zero, for: "terms.json")
        _ = await sync(store, client).run(now: now) { await log.add($0, store) }
        #expect(store.digestFiles().count == 5)

        let more = server(oldFiles(20))
        _ = await sync(store, more).run(now: now)
        for name in oldFiles(20).map({ "\($0).json" }) + ["terms.json"] { await more.set(name, .status(304)) }
        _ = await sync(store, more).run(now: now, checksAll: true) { await log.add($0, store) }
        #expect(await log.digests.isEmpty)
    }
}

// MARK: - まだ公開されていない用語

@Test func unpublishedTermsAreNotAFailure() async throws {
    try await withStore { store, _ in
        let client = server()
        await client.set("terms.json", .status(404))
        let result = await sync(store, client).run(now: now)
        #expect(result == SyncResult(updated: 4, failed: 0, indexFailed: false, termsFailed: false))
        #expect(store.terms().isEmpty)
        #expect(store.lastUpdated == now)
    }
}

@Test func missingTermsFileKeepsStoredTerms() async throws {
    try await withStore { store, _ in
        _ = await sync(store, server()).run(now: now)
        let client = server()
        await client.set("terms.json", .status(404))
        let result = await sync(store, client).run(now: now)
        #expect(!result.termsFailed)
        #expect(result.failed == 0)
        #expect(store.terms().map(\.name) == ["RAG"])
    }
}

@Test func otherTermsErrorsAndMissingDigestsStillFail() async throws {
    try await withStore { store, _ in
        for status in [403, 410, 500] {
            let client = server()
            await client.set("terms.json", .status(status))
            let result = await sync(store, client).run(now: now)
            #expect(result.termsFailed)
            #expect(result.failed == 1)
        }
        for name in ["index.json", "2026-12-23_19.json"] {
            let client = server()
            await client.set(name, .status(404))
            #expect(await sync(store, client).run(now: now).failed == 1)
        }
    }
}
