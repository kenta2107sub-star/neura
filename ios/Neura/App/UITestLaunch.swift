import Foundation
import NeuraCore

/// UI テストからの起動。引数は `-uiTesting <場面名> [-uiTestingDay <日数>] [-uiTestingKeepsData]`。
///
/// 記録と内容は、本物とは別の場所に保存する。開き直した後の動きを確かめるため。
struct UITestLaunch: Equatable {
    let scenario: LaunchScenario
    /// 固定の日付の何日後か。
    let daysLater: Int
    /// 前の起動で保存したものを使う。使わないときは、消してから始める。
    let keepsData: Bool

    static var directory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("uiTesting", isDirectory: true)
    }

    static func requested(in arguments: [String]) -> UITestLaunch? {
        guard let scenario = LaunchScenario.requested(in: arguments) else { return nil }
        var daysLater = 0
        if let flag = arguments.firstIndex(of: "-uiTestingDay") {
            guard let days = arguments.dropFirst(flag + 1).first.flatMap({ Int($0) }) else {
                fatalError("-uiTestingDay needs a number")
            }
            daysLater = days
        }
        return UITestLaunch(
            scenario: scenario, daysLater: daysLater, keepsData: arguments.contains("-uiTestingKeepsData"))
    }

    @MainActor func makeModel(in directory: URL) throws -> AppModel {
        let files = FileManager.default
        if !keepsData, files.fileExists(atPath: directory.path) { try files.removeItem(at: directory) }
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        let records = try RecordStore(
            container: RecordStore.container(at: directory.appendingPathComponent("Records.store")))
        if !keepsData { try scenario.prepare(records) }
        return scenario.makeModel(
            records: records, directory: directory.appendingPathComponent("Content", isDirectory: true),
            daysLater: daysLater)
    }

    /// 許可を求める表示を出さず、設定も本物とは別に保存する。
    @MainActor func makeReminder() -> ReminderScheduler {
        let name = "uiTesting"
        let defaults = UserDefaults(suiteName: name)!
        if !keepsData { defaults.removePersistentDomain(forName: name) }
        let center = InMemoryNotificationCenter(isAllowed: scenario != .notificationsDenied)
        return ReminderScheduler(center: center, defaults: defaults)
    }
}
