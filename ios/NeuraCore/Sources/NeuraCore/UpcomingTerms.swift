import Foundation

/// 通知に載せる用語。アプリが書き、通知の拡張機能が読む。学習の記録は含めない。
public struct UpcomingTerms: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        /// この日から、次の `Entry` の日の前まで出す。
        public let day: DayKey
        /// 出す用語がなければ `nil`。
        public let name: String?
        /// 用語の一言の説明。前の版のアプリが書いたファイルにはない。
        public let short: String?
    }

    /// 日付の順。
    public let entries: [Entry]

    /// 今日の用語と、その後の予定の用語。アプリを開かない日も、画面と同じ予定で進む。
    public init(pick: DailyPick?, schedule: TermSchedule, terms: [Term]) {
        guard let pick else {
            entries = []
            return
        }
        func entry(on day: DayKey, _ termID: String) -> Entry {
            let term = terms.first { $0.id == termID }
            return Entry(day: day, name: term?.name, short: term?.short)
        }
        let later = schedule.slots.filter { $0.day > pick.day }.map { entry(on: $0.day, $0.termID) }
        // 次に出す用語がなければ、今日の用語を明日も出さないように、用語のない日を加える
        let end = Entry(day: pick.day.adding(days: 1), name: nil, short: nil)
        entries = [entry(on: pick.day, pick.termID)] + (later.isEmpty ? [end] : later)
    }

    /// `day` に出す用語の名前。
    public func name(on day: DayKey) -> String? {
        entry(on: day)?.name
    }

    /// 届いた通知の文に、`day` の用語と一言の説明を加えたもの。用語がなければ `nil`。
    /// 記事の見出しは本文に移し、用語との間を1行空ける。
    public func notice(addingTo title: String, body: String, on day: DayKey) -> (title: String, body: String)? {
        guard let entry = entry(on: day), let name = entry.name else { return nil }
        let short = entry.short?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let articles = [title, body].filter { !$0.isEmpty }.joined(separator: "\n")
        return ("📖 今日の用語：\(name)", [short, articles].filter { !$0.isEmpty }.joined(separator: "\n\n"))
    }

    private func entry(on day: DayKey) -> Entry? {
        entries.last { $0.day <= day }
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
