import SwiftUI

/// 設定の1区切り。見出しと行の色を、ほかの画面にそろえる。
@MainActor
struct SettingsSection<Content: View>: View {
    private let title: String
    private let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        Section {
            content
        } header: {
            Text(title)
                .font(.title3)
                .bold()
                .foregroundStyle(Palette.ink)
                // 見出しの左端を、行の囲みの端にそろえる
                .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 10, trailing: 0))
        }
        .listRowBackground(Palette.card)
    }
}
