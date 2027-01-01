import Foundation
import NeuraCore

/// 通知に載せる用語を、通知の拡張機能と共有する場所に書く。
enum SharedTerms {
    static func save(_ terms: UpcomingTerms) {
        // UI テストの見本の用語を、本物の通知に載せない
        guard UITestLaunch.requested(in: ProcessInfo.processInfo.arguments) == nil,
              let bundleID = Bundle.main.bundleIdentifier,
              let folder = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: UpcomingTerms.groupID(bundleID: bundleID))
        else { return }
        // 書けなくても、記事だけの通知になるので、知らせない
        try? terms.write(to: folder)
    }
}
