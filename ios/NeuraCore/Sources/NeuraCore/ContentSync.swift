import Foundation

public struct HTTPResult: Sendable {
    public let status: Int
    public let data: Data
    public let etag: String?

    public init(status: Int, data: Data, etag: String?) {
        self.status = status
        self.data = data
        self.etag = etag
    }
}

public protocol HTTPClient: Sendable {
    /// `etag` があれば `If-None-Match` として送る。
    func get(_ url: URL, etag: String?) async throws -> HTTPResult
}

public enum SyncPlanner {
    /// 取得する配信の名前を新しい順に返す。端末にないものと、直近3日分。
    /// `checksAll` なら、端末にあるものもすべて含む。
    public static func files(
        index: [DigestEntry], cached: Set<String>, todayJST: DayKey, checksAll: Bool = false
    ) -> [String] {
        let recent = todayJST.adding(days: -2)...todayJST
        let names = index
            .filter { ContentStore.isDigestName($0.file) && (!cached.contains($0.file) || recent.contains($0.date)) }
            .map(\.file)
        return Set(names).union(checksAll ? cached : []).sorted(by: >)
    }
}

public struct SyncResult: Sendable, Equatable {
    /// 内容を保存したファイルの数。一覧と用語も数える。
    public var updated: Int
    /// 取得できなかったファイルの数。要求しなかったものも含む。
    /// まだ公開されていない用語（404）は含まない。
    public var failed: Int
    public var indexFailed: Bool
    public var termsFailed: Bool

    public init(updated: Int = 0, failed: Int = 0, indexFailed: Bool = false, termsFailed: Bool = false) {
        self.updated = updated
        self.failed = failed
        self.indexFailed = indexFailed
        self.termsFailed = termsFailed
    }
}

/// GitHub 上の内容を取得して、端末内の保存を更新する。
public actor ContentSync {
    private static let maxRequests = 4
    /// 通信の失敗がこの数だけ続いたら、新しい要求をやめる。
    private static let maxConnectionErrors = 5
    /// 最初に途中の内容を知らせるまでの、配信の数。
    private static let firstStep = 5
    /// その後に知らせるまでの、保存した内容の数。
    private static let step = 25

    private let store: ContentStore
    private let client: any HTTPClient
    private let baseURL: URL
    private let publishInterval: Duration
    private var running: Task<SyncResult, Never>?
    /// 実行中の結果を待った呼び出しの数（テスト用）。
    private(set) var joined = 0

    /// `publishInterval` は、途中の内容を続けて知らせるときに空ける時間。
    public init(
        store: ContentStore, client: any HTTPClient, baseURL: URL, publishInterval: Duration = .seconds(3)
    ) {
        self.store = store
        self.client = client
        self.baseURL = baseURL
        self.publishInterval = publishInterval
    }

    /// 実行中に呼ぶと、新しく始めずにその結果を返す。
    /// 始めた側の Task を取り消すと、新しい要求をやめる。
    /// 取り消された実行を待っていた呼び出しは、自分が取り消されていなければ、改めて実行する。
    ///
    /// `checksAll` なら、端末にある配信もすべて、変わっていないかを確かめる。
    /// 時間がかかるときは、途中で `onProgress` にそこまでの結果を渡す。戻るまで、次の要求は始めない。
    /// 実行中の結果を待つ呼び出しでは、この2つは使わない。
    public func run(
        now: Date, checksAll: Bool = false,
        onProgress: @escaping @Sendable (SyncResult) async -> Void = { _ in }
    ) async -> SyncResult {
        while let running {
            joined += 1
            let result = await running.value
            if !running.isCancelled || Task.isCancelled { return result }
        }
        let task = Task {
            let result = await update(now: now, checksAll: checksAll, onProgress: onProgress)
            running = nil
            return result
        }
        running = task
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private struct Progress {
        var result = SyncResult()
        /// 429 が返ったので、新しい要求をしない。
        var limited = false
        /// 続けて通信に失敗した数。
        var connectionErrors = 0
        var termsFinished = false
        var digestsFinished = 0
        /// 最後に知らせた後に保存した、用語と配信の数。
        var unpublished = 0
        /// 最後に知らせ終えた時刻。
        var published: ContinuousClock.Instant?

        var isStopped: Bool { limited || connectionErrors >= ContentSync.maxConnectionErrors }

        func shouldPublish(interval: Duration) -> Bool {
            guard unpublished > 0 else { return false }
            guard let published else { return termsFinished && digestsFinished >= ContentSync.firstStep }
            return unpublished >= ContentSync.step && published.duration(to: .now) >= interval
        }
    }

    private enum Response: Sendable {
        case received(HTTPResult)
        case connectionError
        /// 通信はできたが、応答を使えない。
        case unusable
    }

    private func update(
        now: Date, checksAll: Bool, onProgress: @Sendable (SyncResult) async -> Void
    ) async -> SyncResult {
        var progress = Progress()
        await fetch([ContentStore.indexName], into: &progress, onProgress: onProgress)
        if !progress.result.indexFailed {
            // 書けなくても、取得した内容は使える
            try? store.setLastUpdated(now)
        }
        // 一覧を取得できなくても、保存済みの一覧があれば使う
        let digests = SyncPlanner.files(
            index: store.index() ?? [], cached: store.digestFiles(),
            todayJST: DayKey(date: now, timeZone: TimeZone(identifier: "Asia/Tokyo")!),
            checksAll: checksAll)
        await fetch([ContentStore.termsName] + digests, into: &progress, onProgress: onProgress)
        return progress.result
    }

    /// `names` の順に要求し、届いたものから保存する。
    private func fetch(
        _ names: [String], into progress: inout Progress, onProgress: @Sendable (SyncResult) async -> Void
    ) async {
        var waiting = names[...]
        await withTaskGroup(of: (String, Response).self) { group in
            var active = 0
            while true {
                while active < Self.maxRequests, !progress.isStopped, !Task.isCancelled,
                      let name = waiting.popFirst() {
                    let isDigest = ContentStore.isDigestName(name)
                    let url = baseURL.appendingPathComponent(isDigest ? "\(name).json" : name)
                    let etag = store.etag(for: name)
                    group.addTask { [client] in (name, await Self.get(url, etag: etag, from: client)) }
                    active += 1
                }
                guard let (name, response) = await group.next() else { break }
                active -= 1
                apply(response, to: name, &progress)
                // 残りがなければ、結果を受け取った側がすぐに読み込む
                let hasMore = active > 0 || (!waiting.isEmpty && !progress.isStopped)
                if hasMore, progress.shouldPublish(interval: publishInterval) {
                    progress.unpublished = 0
                    await onProgress(progress.result)
                    progress.published = .now
                }
            }
        }
        for name in waiting { fail(name, &progress.result) }
    }

    private static func get(_ url: URL, etag: String?, from client: any HTTPClient) async -> Response {
        do {
            return .received(try await client.get(url, etag: etag))
        } catch is URLError {
            return .connectionError
        } catch {
            return .unusable
        }
    }

    private func apply(_ response: Response, to name: String, _ progress: inout Progress) {
        if name == ContentStore.termsName { progress.termsFinished = true }
        if ContentStore.isDigestName(name) { progress.digestsFinished += 1 }
        if case .connectionError = response {
            progress.connectionErrors += 1
        } else {
            progress.connectionErrors = 0
        }
        guard case .received(let response) = response else { return fail(name, &progress.result) }
        switch response.status {
        case 200:
            do {
                try store.save(response.data, as: name, etag: response.etag)
                progress.result.updated += 1
                if name != ContentStore.indexName { progress.unpublished += 1 }
            } catch {
                fail(name, &progress.result)
            }
        case 304 where store.isReadable(name):
            break
        case 404 where name == ContentStore.termsName:
            // 用語がまだ公開されていないだけなので、失敗に数えない。保存済みの用語は残す
            break
        case 429:
            progress.limited = true
            fail(name, &progress.result)
        default:
            fail(name, &progress.result)
        }
    }

    private func fail(_ name: String, _ result: inout SyncResult) {
        result.failed += 1
        if name == ContentStore.indexName { result.indexFailed = true }
        if name == ContentStore.termsName { result.termsFailed = true }
    }
}
