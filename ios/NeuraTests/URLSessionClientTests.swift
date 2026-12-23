import Foundation
import Testing
@testable import Neura

/// 送った要求と、返す応答を決めるサーバーの代わり。
private final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var requests: [URLRequest] = []
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requests.append(request)
        let response = HTTPURLResponse(
            url: request.url!, statusCode: Self.status, httpVersion: "HTTP/1.1", headerFields: ["ETag": "\"new\""])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite(.serialized) struct URLSessionClientTests {
    private let url = URL(string: "https://example.com/data/index.json")!

    private func client(status: Int, body: String, maxBytes: Int = 100) -> URLSessionClient {
        StubProtocol.requests = []
        StubProtocol.status = status
        StubProtocol.body = Data(body.utf8)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return URLSessionClient(configuration: configuration, maxBytes: maxBytes)
    }

    @Test func returnsBodyAndETag() async throws {
        let result = try await client(status: 200, body: "{}").get(url, etag: nil)
        #expect(result.status == 200)
        #expect(result.data == Data("{}".utf8))
        #expect(result.etag == "\"new\"")
        #expect(StubProtocol.requests.first?.value(forHTTPHeaderField: "If-None-Match") == nil)
    }

    @Test func sendsETagAndReportsNotModified() async throws {
        let result = try await client(status: 304, body: "").get(url, etag: "\"old\"")
        #expect(result.status == 304)
        #expect(result.data.isEmpty)
        #expect(StubProtocol.requests.count == 1)
        #expect(StubProtocol.requests.first?.value(forHTTPHeaderField: "If-None-Match") == "\"old\"")
    }

    @Test func rejectsTooLargeResponse() async {
        let client = client(status: 200, body: String(repeating: "a", count: 101))
        await #expect(throws: URLSessionClient.ResponseTooLarge.self) {
            try await client.get(url, etag: nil)
        }
    }
}
