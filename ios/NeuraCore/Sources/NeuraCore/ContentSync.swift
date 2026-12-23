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
    public static func files(index: [DigestEntry], cached: Set<String>, todayJST: DayKey) -> [String] {
        let recent = todayJST.adding(days: -2)...todayJST
        let names = index
            .filter { ContentStore.isDigestName($0.file) && (!cached.contains($0.file) || recent.contains($0.date)) }
            .map(\.file)
        return Set(names).sorted(by: >)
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

    private let store: ContentStore
    private let client: any HTTPClient
    private let baseURL: URL
    private var running: Task<SyncResult, Never>?
    /// 実行中の結果を待った呼び出しの数（テスト用）。
    private(set) var joined = 0

    public init(store: ContentStore, client: any HTTPClient, baseURL: URL) {
        self.store = store
        self.client = client
        self.baseURL = baseURL
    }

    /// 実行中に呼ぶと、新しく始めずにその結果を返す。
    /// 始めた側の Task を取り消すと、新しい要求をやめる。
    /// 取り消された実行を待っていた呼び出しは、自分が取り消されていなければ、改めて実行する。
    public func run(now: Date) async -> SyncResult {
        while let running {
            joined += 1
            let result = await running.value
            if !running.isCancelled || Task.isCancelled { return result }
        }
        let task = Task {
            let result = await update(now: now)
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
    }

    private func update(now: Date) async -> SyncResult {
        var progress = Progress()
        await fetch([ContentStore.indexName], into: &progress)
        if !progress.result.indexFailed {
            // 書けなくても、取得した内容は使える
            try? store.setLastUpdated(now)
        }
        // 一覧を取得できなくても、保存済みの一覧があれば使う
        let digests = SyncPlanner.files(
            index: store.index() ?? [], cached: store.digestFiles(),
            todayJST: DayKey(date: now, timeZone: TimeZone(identifier: "Asia/Tokyo")!))
        await fetch([ContentStore.termsName] + digests, into: &progress)
        return progress.result
    }

    /// `names` の順に要求し、届いたものから保存する。
    private func fetch(_ names: [String], into progress: inout Progress) async {
        var waiting = names[...]
        await withTaskGroup(of: (String, HTTPResult?).self) { group in
            var active = 0
            while true {
                while active < Self.maxRequests, !progress.limited, !Task.isCancelled,
                      let name = waiting.popFirst() {
                    let isDigest = ContentStore.isDigestName(name)
                    let url = baseURL.appendingPathComponent(isDigest ? "\(name).json" : name)
                    let etag = store.etag(for: name)
                    group.addTask { [client] in (name, try? await client.get(url, etag: etag)) }
                    active += 1
                }
                guard let (name, response) = await group.next() else { break }
                active -= 1
                if response?.status == 429 { progress.limited = true }
                apply(response, to: name, &progress.result)
            }
        }
        for name in waiting { fail(name, &progress.result) }
    }

    private func apply(_ response: HTTPResult?, to name: String, _ result: inout SyncResult) {
        switch response?.status {
        case 200:
            do {
                try store.save(response!.data, as: name, etag: response!.etag)
                result.updated += 1
            } catch {
                fail(name, &result)
            }
        case 304 where store.isReadable(name):
            break
        case 404 where name == ContentStore.termsName:
            // 用語がまだ公開されていないだけなので、失敗に数えない。保存済みの用語は残す
            break
        default:
            fail(name, &result)
        }
    }

    private func fail(_ name: String, _ result: inout SyncResult) {
        result.failed += 1
        if name == ContentStore.indexName { result.indexFailed = true }
        if name == ContentStore.termsName { result.termsFailed = true }
    }
}
