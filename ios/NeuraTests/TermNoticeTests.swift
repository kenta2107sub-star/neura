import NeuraCore
import XCTest

/// 通知の拡張機能が出す文。`NeuraCore` のテストは Xcode 15.2 では動かないので、ここでも確かめる。
final class TermNoticeTests: XCTestCase {
    private let day = DayKey("2026-12-23")!

    private func notice(_ entry: String, body: String = "💡 A\n🔬 B") throws -> (title: String, body: String)? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let encodedDay = String(decoding: try JSONEncoder().encode(day), as: UTF8.self)
        try Data("{\"entries\":[{\"day\":\(encodedDay)\(entry)}]}".utf8)
            .write(to: folder.appendingPathComponent("upcoming-terms.json"))
        return try UpcomingTerms(folder: folder).notice(addingTo: "今日の記事 2本", body: body, on: day)
    }

    func testTermAndShortComeBeforeTheArticles() throws {
        let notice = try XCTUnwrap(self.notice(#","name":"RAG","short":"資料を検索してから答える仕組み""#))
        XCTAssertEqual(notice.title, "📖 今日の用語：RAG")
        XCTAssertEqual(notice.body, "資料を検索してから答える仕組み\n\n今日の記事 2本\n💡 A\n🔬 B")
    }

    /// 前の版のアプリが書いたファイルには、説明がない。
    func testMissingShortLeavesNoBlankLine() throws {
        let notice = try XCTUnwrap(self.notice(#","name":"RAG""#))
        XCTAssertEqual(notice.body, "今日の記事 2本\n💡 A\n🔬 B")
        XCTAssertEqual(try XCTUnwrap(self.notice(#","name":"RAG","short":" ""#, body: "")).body, "今日の記事 2本")
    }

    func testNoTermKeepsTheOriginalNotice() throws {
        XCTAssertNil(try self.notice(""))
    }
}
