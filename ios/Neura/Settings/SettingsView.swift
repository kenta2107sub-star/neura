import NeuraCore
import SwiftUI

/// 設定。学習の記録は変えない。
@MainActor
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                NoticeSection()
                UpdateSection()
                AboutSection()
            }
            .scrollContentBackground(.hidden)
            .background(Palette.form)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

@MainActor
private struct UpdateSection: View {
    @Environment(AppModel.self) private var model
    /// 「今すぐ更新」が終わったか。
    @State private var hasUpdated = false

    var body: some View {
        SettingsSection("更新") {
            LabeledContent("最終更新") {
                Text(model.lastUpdatedText ?? "まだ更新していません").foregroundStyle(Palette.note)
            }
            if model.isUpdating {
                // 同じ部品を使い回すと、2回目から動かないことがある
                ProgressView("更新中").id(model.updateCount)
            } else {
                Button("今すぐ更新") { update() }
                if hasUpdated {
                    Text(model.updateFailureText ?? "更新しました")
                        .foregroundStyle(Palette.note)
                        .accessibilityIdentifier("update-result")
                }
            }
        }
    }

    private func update() {
        Task {
            // 前に取得した記事が後から直されていれば、それも取り直す
            await model.refresh(force: true, checksAll: true)
            hasUpdated = true
        }
    }
}

@MainActor
private struct AboutSection: View {
    var body: some View {
        SettingsSection("このアプリについて") {
            LabeledContent("アプリの版") { Text(version).foregroundStyle(Palette.note) }
            Text("記事は、Neura が毎日集めて GitHub で公開しているデータから取得します。")
            Text("用語の解説は、AIが出典をもとに作成しています。")
            NavigationLink("絵の著作権（Lucide、Feather）") { LicenseView() }
                .accessibilityIdentifier("open-license")
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "不明"
    }
}
