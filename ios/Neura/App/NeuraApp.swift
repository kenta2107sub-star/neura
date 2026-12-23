import NeuraCore
import SwiftUI

@main
struct NeuraApp: App {
    @State private var launch = Launch.open()

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let model):
                RootView().environment(model)
            case .failed(let error):
                RecordErrorView(error: error) { launch = Launch.open() }
            }
        }
    }
}

/// 起動の結果。記録を開けないときは、消したり作り直したりせず、画面で知らせる。
@MainActor
enum Launch {
    case ready(AppModel)
    case failed(any Error)

    static func open() -> Launch {
        do {
            return .ready(try makeModel())
        } catch {
            return .failed(error)
        }
    }

    private static func makeModel() throws -> AppModel {
        if let launch = UITestLaunch.requested(in: ProcessInfo.processInfo.arguments) {
            return try launch.makeModel(in: UITestLaunch.directory)
        }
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
