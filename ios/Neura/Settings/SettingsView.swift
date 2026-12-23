import NeuraCore
import SwiftUI

/// 設定。学習の記録は変えない。
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ReminderSection()
                UpdateSection()
                AboutSection()
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        // 更新で決まった今日の用語を、保存できないことがある
        .saveErrorAlert()
    }
}

private struct UpdateSection: View {
    @Environment(AppModel.self) private var model
    /// 「今すぐ更新」が終わったか。
    @State private var hasUpdated = false

    var body: some View {
        Section("更新") {
            LabeledContent("最終更新", value: model.lastUpdatedText ?? "まだ更新していません")
            if model.isUpdating {
                ProgressView("更新中")
            } else {
                Button("今すぐ更新") { update() }
                if hasUpdated {
                    Text(model.lastUpdateFailed ? "更新できませんでした" : "更新しました")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("update-result")
                }
            }
        }
    }

    private func update() {
        Task {
            await model.refresh(force: true)
            hasUpdated = true
        }
    }
}

private struct AboutSection: View {
    var body: some View {
        Section("このアプリについて") {
            LabeledContent("アプリの版", value: version)
            Text("記事は、Neura が毎日集めて GitHub で公開しているデータから取得します。")
            Text("用語の解説は、AIが出典をもとに作成しています。")
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "不明"
    }
}
