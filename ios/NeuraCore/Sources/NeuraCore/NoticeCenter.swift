import Foundation

public enum NoticePermission: Sendable {
    case notAsked, denied, allowed
}

/// 通知の許可と、この iPhone の宛先。
@MainActor public protocol NoticeCenter: AnyObject {
    /// `register()` の結果。宛先を取得できなければ `nil`。
    var onAddress: (@MainActor (Data?) -> Void)? { get set }
    func permission() async -> NoticePermission
    /// まだ決めていなければ、許可を求める表示を出す。
    func requestPermission() async throws -> Bool
    /// この iPhone の宛先を求める。宛先は変わることがあるので、オンの間は起動するたびに呼ぶ。
    func register()
    func unregister()
    /// 前の版が予約した、毎日くり返す通知を消す。
    func removeDailyReminder()
}

/// iOS の通知を使わない代わり。UI テストで使う。
@MainActor public final class InMemoryNoticeCenter: NoticeCenter {
    public var onAddress: (@MainActor (Data?) -> Void)?
    private let isAllowed: Bool

    public init(isAllowed: Bool) {
        self.isAllowed = isAllowed
    }

    public func permission() async -> NoticePermission { isAllowed ? .allowed : .denied }
    public func requestPermission() async throws -> Bool { isAllowed }
    public func register() { onAddress?(Data(repeating: 0xAB, count: 32)) }
    public func unregister() {}
    public func removeDailyReminder() {}
}
