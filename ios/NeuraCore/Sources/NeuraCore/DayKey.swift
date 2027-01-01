import Foundation

/// 時刻とタイムゾーンを持たない年月日。
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    private let year: Int
    private let month: Int
    private let day: Int

    /// `YYYY-MM-DD` 形式の実在する日付だけを受け付ける。
    public init?(_ iso: String) {
        let parts = iso.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.utf8.count) == [4, 2, 2],
              parts.allSatisfy({ $0.utf8.allSatisfy { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) } }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
        // 2月30日のような日付は、暦を通すと別の日になる
        guard Self(date: date, timeZone: .gmt) == self else { return nil }
    }

    /// その瞬間が、指定したタイムゾーンで何日かを表す。
    public init(date: Date, timeZone: TimeZone) {
        let parts = Self.calendar(timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    private init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public func adding(days: Int) -> DayKey {
        DayKey(date: Self.calendar(.gmt).date(byAdding: .day, value: days, to: date)!, timeZone: .gmt)
    }

    /// `other` が後の日なら正の値。
    public func days(until other: DayKey) -> Int {
        Self.calendar(.gmt).dateComponents([.day], from: date, to: other.date).day!
    }

    /// `12月23日(水)`。`today` と違う年は `2025年12月23日(火)`。端末の言語や暦の設定で変わらない。
    public func displayText(today: DayKey) -> String {
        "\(dateText(today: today))(\(weekdayText))"
    }

    /// 曜日のない日付。今年でなければ、年を付ける。
    public func dateText(today: DayKey) -> String {
        year == today.year ? "\(month)月\(day)日" : "\(year)年\(month)月\(day)日"
    }

    /// 「水」のような1文字。
    public var weekdayText: String {
        ["日", "月", "火", "水", "木", "金", "土"][Self.calendar(.gmt).component(.weekday, from: date) - 1]
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let value = DayKey(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a YYYY-MM-DD date")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    /// UTC の正午。日数の計算が日付の境目の影響を受けないようにする。
    private var date: Date {
        Self.calendar(.gmt).date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

extension Date {
    /// `12月23日(水) 19:00`。
    public func displayText(in timeZone: TimeZone, today: DayKey) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = calendar.dateComponents([.hour, .minute], from: self)
        return DayKey(date: self, timeZone: timeZone).displayText(today: today)
            + String(format: " %d:%02d", time.hour!, time.minute!)
    }
}
