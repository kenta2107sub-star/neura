import Foundation
import NeuraCore

/// ファイル名ごとに決めた応答を返す。応答がないものは、通信できないことにする。
actor FakeClient: HTTPClient {
    enum Response {
        case ok(Data, etag: String? = nil)
        case status(Int)
    }

    private var responses: [String: Response]
    private var delays: [String: Duration] = [:]
    private var defaultDelay = Duration.zero
    private var active = 0
    private(set) var maxActive = 0
    /// 要求された順。
    private(set) var urls: [URL] = []
    private(set) var sentETags: [String: String?] = [:]

    var names: [String] { urls.map(\.lastPathComponent) }

    init(_ responses: [String: Response]) {
        self.responses = responses
    }

    func set(_ name: String, _ response: Response) {
        responses[name] = response
    }

    func setDelay(_ delay: Duration, for name: String? = nil, except: String? = nil) {
        if let name { delays[name] = delay } else { defaultDelay = delay }
        if let except { delays[except] = .zero }
    }

    func waitForRequest() async {
        while urls.isEmpty { await Task.yield() }
    }

    func get(_ url: URL, etag: String?) async throws -> HTTPResult {
        let name = url.lastPathComponent
        urls.append(url)
        sentETags.updateValue(etag, forKey: name)
        active += 1
        maxActive = max(maxActive, active)
        defer { active -= 1 }
        try await Task.sleep(for: delays[name] ?? defaultDelay)
        switch responses[name] {
        case let .ok(data, etag): return HTTPResult(status: 200, data: data, etag: etag)
        case let .status(status): return HTTPResult(status: status, data: Data(), etag: nil)
        case nil: throw URLError(.notConnectedToInternet)
        }
    }
}
