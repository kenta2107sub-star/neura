import NeuraCore
import SwiftUI

/// 取得した内容がまだないときの表示。
struct NoContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.isUpdating {
            ProgressView("読み込み中")
        } else if model.lastUpdateFailed {
            ContentUnavailableView {
                Label("通信できる場所で更新してください", systemImage: "wifi.slash")
            } actions: {
                Button("再試行") { Task { await model.refresh(force: true) } }
                    .buttonStyle(.borderedProminent)
            }
        } else if model.lastUpdated == nil {
            // 起動した直後
            ProgressView("読み込み中")
        } else {
            ContentUnavailableView("記事はまだありません", systemImage: "newspaper")
        }
    }
}

/// 保存済みの内容を出しているときに、更新の失敗を知らせる。
struct UpdateFailureNotice: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("更新できなかった内容があります", systemImage: "exclamationmark.triangle")
            if let text = model.lastUpdatedText { Text("最終更新：\(text)") }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}
