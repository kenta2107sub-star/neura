import Foundation
import NeuraCore

/// 起動引数 `-uiTesting <場面名>` で使う、固定のデータと日時。記録は端末に残さない。
enum LaunchScenario: String {
    /// `Fixtures` の内容があり、記録はない。
    case standard

    static func requested(in arguments: [String]) -> LaunchScenario? {
        guard let flag = arguments.firstIndex(of: "-uiTesting") else { return nil }
        let name = arguments.dropFirst(flag + 1).first ?? ""
        guard let scenario = LaunchScenario(rawValue: name) else {
            // 場面名を間違えたときに、本物の記録を使わないようにする
            fatalError("unknown scene: \(name)")
        }
        return scenario
    }

    @MainActor func makeModel() -> AppModel {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("uiTesting-\(UUID().uuidString)", isDirectory: true)
        let store = ContentStore(directory: directory)
        // 2026-12-23 12:00 JST
        let noon = Date(timeIntervalSince1970: 1_797_994_800)
        return AppModel(
            records: InMemoryRecordStore(), store: store,
            sync: ContentSync(store: store, client: FixtureClient(), baseURL: URL(fileURLWithPath: "/")),
            deviceTimeZone: { TimeZone(identifier: "Asia/Tokyo")! }, now: { noon })
    }
}

/// アプリに入れた `Fixtures/fixture-<名前>.json` を、サーバーの応答として返す。
struct FixtureClient: HTTPClient {
    func get(_ url: URL, etag: String?) async throws -> HTTPResult {
        let name = "fixture-" + url.deletingPathExtension().lastPathComponent
        guard let file = Bundle.main.url(forResource: name, withExtension: "json") else {
            return HTTPResult(status: 404, data: Data(), etag: nil)
        }
        return HTTPResult(status: 200, data: try Data(contentsOf: file), etag: nil)
    }
}
