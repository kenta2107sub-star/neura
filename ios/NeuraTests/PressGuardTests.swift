import XCTest
@testable import Neura

/// 「めくる」と回答のボタンを続けて押したときに、後の1回を受け付けないことの確認。
@MainActor
final class PressGuardTests: XCTestCase {
    func testSecondPressWithinIntervalIsIgnored() {
        var press = PressGuard()
        let start = ContinuousClock.now
        XCTAssertTrue(press.accepts(at: start))
        XCTAssertFalse(press.accepts(at: start.advanced(by: .milliseconds(1))))
        XCTAssertFalse(press.accepts(at: start.advanced(by: .milliseconds(399))))
        XCTAssertTrue(press.accepts(at: start.advanced(by: .milliseconds(400))))
    }

    func testIgnoredPressDoesNotExtendTheWait() {
        var press = PressGuard()
        let start = ContinuousClock.now
        XCTAssertTrue(press.accepts(at: start))
        XCTAssertFalse(press.accepts(at: start.advanced(by: .milliseconds(300))))
        XCTAssertTrue(press.accepts(at: start.advanced(by: .milliseconds(500))))
        XCTAssertFalse(press.accepts(at: start.advanced(by: .milliseconds(800))))
    }
}
