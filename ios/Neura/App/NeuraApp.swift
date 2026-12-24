import NeuraCore
import SwiftUI
import UserNotifications

@main @MainActor
struct NeuraApp: App {
    @State private var launch = Launch.open()
    private let navigation: AppNavigation
    /// 通知センターは弱い参照しか持たないので、ここで持つ。
    private let responder: ReminderResponder

    init() {
        let navigation = AppNavigation()
        self.navigation = navigation
        responder = ReminderResponder(navigation: navigation)
        // 通知を押して起動したことを受け取るため、起動が終わる前に決める
        UNUserNotificationCenter.current().delegate = responder
    }

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let model, let reminder):
                RootView(navigation: navigation).environment(model).environment(reminder)
            case .failed(let error):
                RecordErrorView(error: error) { launch = Launch.open() }
            }
        }
    }
}

/// 起動の結果。記録を開けないときは、消したり作り直したりせず、画面で知らせる。
@MainActor
enum Launch {
    case ready(AppModel, ReminderScheduler)
    case failed(any Error)

    static func open() -> Launch {
        do {
            if let launch = UITestLaunch.requested(in: ProcessInfo.processInfo.arguments) {
                return .ready(try launch.makeModel(in: UITestLaunch.directory), launch.makeReminder())
            }
            return .ready(
                try makeModel(), ReminderScheduler(center: SystemNotificationCenter(), defaults: .standard))
        } catch {
            return .failed(error)
        }
    }

    private static func makeModel() throws -> AppModel {
        let support = URL.applicationSupportDirectory
        let content = try contentDirectory(in: support)
        let container = try RecordStore.container(at: support.appendingPathComponent("Records.store"))
        let store = ContentStore(directory: content)
        return AppModel(
            records: try RecordStore(container: container), store: store,
            sync: ContentSync(store: store, client: URLSessionClient(), baseURL: dataURL))
    }

    /// 取得し直せる内容の置き場所。バックアップに含めない。
    private static func contentDirectory(in support: URL) throws -> URL {
        var directory = support.appendingPathComponent("Content", isDirectory: true)
        // 初回は Application Support もないので、ここで作る
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        return directory
    }

    private static let dataURL = URL(
        string: "https://raw.githubusercontent.com/kenta2107sub-star/neura/main/docs/data/")!
}
