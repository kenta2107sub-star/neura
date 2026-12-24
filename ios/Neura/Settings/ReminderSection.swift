import NeuraCore
import SwiftUI

/// 毎日の通知のオン・オフと時刻。
@MainActor
struct ReminderSection: View {
    @Environment(ReminderScheduler.self) private var reminder
    @State private var isOn = false
    @State private var time = Date()
    /// オンにする処理の途中か。許可を選ぶまで続く。
    @State private var isEnabling = false

    var body: some View {
        // `Section` に付けた処理は、行ごとに呼ばれることがある。部品に付ける
        SettingsSection("通知") {
            Toggle("毎日の通知", isOn: $isOn)
                .accessibilityIdentifier("reminder-switch")
                .onAppear { show() }
                .onChange(of: isOn) { switchChanged() }
                // iOS の設定で許可を取り消すと、画面の外で変わる
                .onChange(of: reminder.isEnabled) { show() }
            DatePicker("時刻", selection: $time, displayedComponents: .hourAndMinute)
                .onChange(of: time) { timeChanged() }
            ReminderProblemRows()
        }
        .disabled(isEnabling)
    }

    /// 保存されている設定を画面に出す。
    private func show() {
        isOn = reminder.isEnabled
        time = reminder.time.date(in: .current)
    }

    private func switchChanged() {
        // `show()` で変わったときは何もしない
        guard isOn != reminder.isEnabled else { return }
        guard isOn else { return reminder.disable() }
        let selected = ReminderTime(date: time, timeZone: .current)
        isEnabling = true
        Task {
            await reminder.enable(hour: selected.hour, minute: selected.minute)
            isEnabling = false
            show()
        }
    }

    private func timeChanged() {
        let date = time
        let selected = ReminderTime(date: date, timeZone: .current)
        guard selected != reminder.time else { return }
        Task {
            await reminder.changeTime(to: selected)
            // 変えられなかったら、前の時刻に戻す。その間に選び直していれば、そちらに任せる
            if reminder.time != selected, time == date { show() }
        }
    }
}

@MainActor
private struct ReminderProblemRows: View {
    @Environment(ReminderScheduler.self) private var reminder
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch reminder.problem {
        case .denied:
            Text("iOS の設定で、Neura の通知が許可されていません。")
            Button("iOS の設定を開く") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .failed:
            Text("通知を設定できませんでした。もう一度お試しください。")
        case nil:
            EmptyView()
        }
    }
}
