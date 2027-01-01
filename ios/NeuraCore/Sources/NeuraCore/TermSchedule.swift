import Foundation

/// 「今日の用語」の履歴と予定。画面と通知は、どちらもこの予定の用語を出す。
public struct TermSchedule: Codable, Sendable, Equatable {
    public struct Slot: Codable, Sendable, Equatable {
        /// 出し始める日。次の `Slot` の日の前まで出す。
        public let day: DayKey
        public let termID: String
        public let origin: TermOrigin

        public init(day: DayKey, termID: String, origin: TermOrigin) {
            self.day = day
            self.termID = termID
            self.origin = origin
        }
    }

    /// 日付の順。過ぎた日の分は、各用語を最後に出した日を知るために残す。
    public let slots: [Slot]

    public init(slots: [Slot] = []) {
        // 日付の順でないと、その日の用語を正しく選べない
        self.slots = slots.sorted { $0.day < $1.day }
    }

    public func slot(on day: DayKey) -> Slot? {
        slots.last { $0.day <= day }
    }
}

/// `TermSchedule` を保存するファイル。復習の記録とは分け、読めなくても記録に影響しないようにする。
public struct TermScheduleFile: Sendable {
    private let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("TermSchedule.json")
    }

    /// ファイルがないときと読めないときは、空の予定。
    public func load() -> TermSchedule {
        guard let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode(TermSchedule.self, from: data)
        else { return TermSchedule() }
        return TermSchedule(slots: saved.slots)
    }

    public func save(_ schedule: TermSchedule) throws {
        try JSONEncoder().encode(schedule).write(to: url, options: .atomic)
    }
}
