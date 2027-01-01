import NeuraCore
import SwiftUI

/// 記事が届いたときの通知のオン・オフと、この iPhone の宛先。
@MainActor
struct NoticeSection: View {
    @Environment(NoticeSettings.self) private var notice
    @State private var isOn = false
    /// オンにする処理の途中か。許可を選ぶまで続く。
    @State private var isEnabling = false

    var body: some View {
        // `Section` に付けた処理は、行ごとに呼ばれることがある。部品に付ける
        SettingsSection("通知") {
            Toggle("記事が届いたら通知", isOn: $isOn)
                .accessibilityIdentifier("notice-switch")
                .onAppear { isOn = notice.isEnabled }
                .onChange(of: isOn) { switchChanged() }
                // iOS の設定で許可を取り消すと、画面の外で変わる
                .onChange(of: notice.isEnabled) { isOn = notice.isEnabled }
            if notice.isEnabled { NoticeAddressRows() }
            NoticeProblemRows()
        }
        .disabled(isEnabling)
    }

    private func switchChanged() {
        // 保存した設定を画面に出したときは、何もしない
        guard isOn != notice.isEnabled else { return }
        guard isOn else { return notice.disable() }
        isEnabling = true
        Task {
            await notice.enable()
            isEnabling = false
            isOn = notice.isEnabled
        }
    }
}

/// この iPhone の宛先。GitHub に登録するために、コピーして使う。
@MainActor
private struct NoticeAddressRows: View {
    @Environment(NoticeSettings.self) private var notice

    var body: some View {
        if notice.address != nil {
            VStack(alignment: .leading, spacing: 4) {
                Text("この iPhone の宛先")
                Text(explanation)
                    .font(.footnote)
                    .foregroundStyle(notice.addressState == .changed ? Palette.destructive : Palette.note)
                    .accessibilityIdentifier("notice-address-state")
            }
            Button("宛先をコピー") { copy() }.accessibilityIdentifier("copy-notice-address")
        } else if notice.problem == nil {
            Text("宛先を取得しています").foregroundStyle(Palette.note)
        }
    }

    private var explanation: String {
        switch notice.addressState {
        case .new: "コピーして GitHub に登録すると、通知が届くようになります。"
        case .changed: "宛先が変わりました。コピーして、GitHub に登録し直してください。"
        case .copied: "コピーしました。GitHub に登録した宛先と同じなら、通知が届きます。"
        }
    }

    private func copy() {
        guard let address = notice.copyAddress() else { return }
        // Mac に貼れるように共有はするが、長くは残さない
        UIPasteboard.general.setItems(
            [[UIPasteboard.typeAutomatic: address]], options: [.expirationDate: Date().addingTimeInterval(600)])
    }
}

@MainActor
private struct NoticeProblemRows: View {
    @Environment(NoticeSettings.self) private var notice
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch notice.problem {
        case .denied:
            Text("iOS の設定で、Neura の通知が許可されていません。")
            Button("iOS の設定を開く") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .failed:
            Text("通知を設定できませんでした。通信できる場所で、もう一度お試しください。")
        case nil:
            EmptyView()
        }
    }
}
