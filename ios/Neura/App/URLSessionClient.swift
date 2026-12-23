import Foundation
import NeuraCore

/// GitHub からの取得。変更の有無は `ETag` で確かめるため、`URLCache` は使わない。
struct URLSessionClient: HTTPClient {
    struct ResponseTooLarge: Error {}

    private let session: URLSession
    private let maxBytes: Int

    init(configuration: URLSessionConfiguration = .ephemeral, maxBytes: Int = 20 * 1024 * 1024) {
        configuration.urlCache = nil
        // 少しずつ届き続ける応答も、いつかは打ち切る
        configuration.timeoutIntervalForResource = 120
        session = URLSession(configuration: configuration)
        self.maxBytes = maxBytes
    }

    func get(_ url: URL, etag: String?) async throws -> HTTPResult {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        // 大きすぎる応答をメモリに読み込まないように、ファイルに受け取って大きさを調べる
        let (file, response) = try await session.download(for: request)
        defer { try? FileManager.default.removeItem(at: file) }
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        let etag = response.value(forHTTPHeaderField: "ETag")
        // 変更なしの応答に本文はない。受け取ったファイルを当てにしない
        if response.statusCode == 304 { return HTTPResult(status: 304, data: Data(), etag: etag) }
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= maxBytes else { throw ResponseTooLarge() }
        return HTTPResult(status: response.statusCode, data: try Data(contentsOf: file), etag: etag)
    }
}
