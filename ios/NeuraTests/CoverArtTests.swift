import XCTest
@testable import Neura

final class CoverArtTests: XCTestCase {
    /// 起動するたびに絵が変わらないように、値を固定して確かめる。
    func testSeedDependsOnlyOnTheTitle() {
        XCTAssertEqual(CoverRandom.seed(for: "A"), 7 * 31 + 65)
        XCTAssertNotEqual(CoverRandom.seed(for: "RAG の事例"), CoverRandom.seed(for: "RAG の研究"))
    }

    func testRandomIsRepeatableAndInRange() {
        var first = CoverRandom(seed: 42), second = CoverRandom(seed: 42)
        let values = (0..<200).map { _ in first.next() }
        XCTAssertEqual(values, (0..<200).map { _ in second.next() })
        XCTAssertTrue(values.allSatisfy { (0..<1).contains($0) })
        XCTAssertGreaterThan(Set(values).count, 150)
    }
}
