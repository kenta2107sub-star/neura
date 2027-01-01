import XCTest
@testable import Neura

/// 送った要求と、返す応答を決めるサーバーの代わり。
private final class StubProtocol: URLProtocol {
    static var requests: [URLRequest] = []
    static var status = 200
    static var body = Data()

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

final class URLSessionClientTests: XCTestCase {
    private let url = URL(string: "https://example.com/data/index.json")!

    private func client(status: Int, body: String, maxBytes: Int = 100) -> URLSessionClient {
        StubProtocol.requests = []
        StubProtocol.status = status
        StubProtocol.body = Data(body.utf8)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return URLSessionClient(configuration: configuration, maxBytes: maxBytes)
    }

    func testReturnsBodyAndETag() async throws {
        let result = try await client(status: 200, body: "{}").get(url, etag: nil)
        XCTAssertEqual(result.status, 200)
        XCTAssertEqual(result.data, Data("{}".utf8))
        XCTAssertEqual(result.etag, "\"new\"")
        XCTAssertNil(StubProtocol.requests.first?.value(forHTTPHeaderField: "If-None-Match"))
    }

    func testSendsETagAndReportsNotModified() async throws {
        let result = try await client(status: 304, body: "").get(url, etag: "\"old\"")
        XCTAssertEqual(result.status, 304)
        XCTAssertTrue(result.data.isEmpty)
        XCTAssertEqual(StubProtocol.requests.count, 1)
        XCTAssertEqual(StubProtocol.requests.first?.value(forHTTPHeaderField: "If-None-Match"), "\"old\"")
    }

    func testRejectsTooLargeResponse() async {
        let client = client(status: 200, body: String(repeating: "a", count: 101))
        do {
            _ = try await client.get(url, etag: nil)
            XCTFail("大きすぎる応答を受け取った")
        } catch {
            XCTAssertTrue(error is URLSessionClient.ResponseTooLarge, "\(error)")
        }
    }
}
