import Foundation

/// 通知に載せる用語。アプリが書き、通知の拡張機能が読む。学習の記録は含めない。
public struct UpcomingTerms: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        /// この日から、次の `Entry` の日の前まで出す。
        public let day: DayKey
        /// 出す用語がなければ `nil`。
        public let name: String?
    }

    /// 日付の順。
    public let entries: [Entry]

    /// 今日の用語と、それに答えてあれば、明日の用語。
    /// 答えていない用語は日付が変わっても続けて出るので、アプリを開かない日も合う。
    public init(pick: DailyPick?, terms: [Term], status: [String: TermStatus]) {
        func name(_ pick: DailyPick?) -> String? {
            pick.flatMap { pick in terms.first { $0.id == pick.termID }?.name }
        }
        guard let pick else {
            entries = []
            return
        }
        var entries = [Entry(day: pick.day, name: name(pick))]
        if pick.isResolved {
            let tomorrow = pick.day.adding(days: 1)
            let next = TermPicker.pick(today: tomorrow, terms: terms, status: status, previous: pick)
            entries.append(Entry(day: tomorrow, name: name(next)))
        }
        self.entries = entries
    }

    /// `day` に出す用語の名前。
    public func name(on day: DayKey) -> String? {
        entries.last { $0.day <= day }?.name
    }

    // MARK: - 保存

    private static let fileName = "upcoming-terms.json"

    public init(folder: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: folder.appendingPathComponent(Self.fileName)))
    }

    public func write(to folder: URL) throws {
        // 途中まで書いたものを、拡張機能に読ませない
        try JSONEncoder().encode(self).write(to: folder.appendingPathComponent(Self.fileName), options: .atomic)
    }

    /// アプリと拡張機能の共有の場所の名前。`bundleID` は、どちらの識別名でもよい。
    public static func groupID(bundleID: String) -> String {
        let suffix = ".Notification"
        return "group." + (bundleID.hasSuffix(suffix) ? String(bundleID.dropLast(suffix.count)) : bundleID)
    }
}
