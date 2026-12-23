import Foundation

/// 通知を出す時刻。端末の時刻で数える。
public struct ReminderTime: Sendable, Equatable {
    public let hour: Int
    public let minute: Int

    public static let standard = ReminderTime(hour: 19, minute: 30)

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    /// 時刻を選ぶ部品が使う `Date` から作る。日付は使わない。
    public init(date: Date, timeZone: TimeZone) {
        let parts = Self.calendar(timeZone).dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour!, minute: parts.minute!)
    }

    public func date(in timeZone: TimeZone) -> Date {
        // 夏時間の切り替えがない日を使う
        let parts = DateComponents(year: 2026, month: 1, day: 15, hour: hour, minute: minute)
        return Self.calendar(timeZone).date(from: parts)!
    }

    private static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

/// 毎日くり返す通知。アプリが予約する通知はこの1件だけで、同じ `id` の予約は置き換わる。
public struct DailyNotification: Sendable, Equatable {
    public let id = "daily-reminder"
    public let title = "Neura"
    public let body = "今日の用語と記事を確認しましょう"
    public let time: ReminderTime

    public init(time: ReminderTime) {
        self.time = time
    }
}

public enum ReminderPermission: Sendable {
    case notAsked, denied, allowed
}

/// 通知の許可と予約。
@MainActor public protocol NotificationCenterProtocol: AnyObject {
    func permission() async -> ReminderPermission
    /// まだ決めていなければ、許可を求める表示を出す。
    func requestPermission() async throws -> Bool
    func add(_ notification: DailyNotification) async throws
    func isPending(id: String) async -> Bool
    func remove(id: String)
}

/// iOS の通知を使わない代わり。UI テストで使う。
@MainActor public final class InMemoryNotificationCenter: NotificationCenterProtocol {
    private let isAllowed: Bool
    private var pending: Set<String> = []

    public init(isAllowed: Bool) {
        self.isAllowed = isAllowed
    }

    public func permission() async -> ReminderPermission { isAllowed ? .allowed : .denied }
    public func requestPermission() async throws -> Bool { isAllowed }
    public func add(_ notification: DailyNotification) async throws { pending.insert(notification.id) }
    public func isPending(id: String) async -> Bool { pending.contains(id) }
    public func remove(id: String) { pending.remove(id) }
}
