import Foundation
import NeuraCore
import Testing

/// アプリの UI テストで使う固定のデータ（`ios/Neura/Fixtures`）が、すべて読めることの確認。
@Test func appFixturesAreReadable() throws {
    let directory = dataDirectory.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("ios/Neura/Fixtures")
    func data(_ name: String) throws -> Data {
        try Data(contentsOf: directory.appendingPathComponent("fixture-\(name).json"))
    }
    let index = try ContentDecoder.index(data("index"))
    #expect(index.map(\.file) == ["2026-12-23_19", "2026-12-22_19"])
    for entry in index {
        #expect(try ContentDecoder.digest(data(entry.file)).articles.count == entry.count)
    }
    #expect(try ContentDecoder.terms(data("terms")).map(\.id) == ["rag", "llm-slm", "moe"])
}
