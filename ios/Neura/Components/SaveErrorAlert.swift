import NeuraCore
import SwiftUI

extension View {
    /// 記録を保存できなかったことを知らせる。`RootView` と、記録を変えるシートのそれぞれに付ける。
    /// 重なっているときは、一番上の画面だけが表示する。
    @MainActor func saveErrorAlert() -> some View {
        modifier(SaveErrorAlert())
    }
}

@MainActor
private struct SaveErrorAlert: ViewModifier {
    /// 表示中の画面。後から出た画面ほど後ろに並ぶ。
    @MainActor private static var visible: [UUID] = []

    @Environment(AppModel.self) private var model
    @State private var id = UUID()
    /// 閉じる動きの間も文面が残るように、`model` とは別に持つ。
    @State private var message = ""
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                if !Self.visible.contains(id) { Self.visible.append(id) }
                present()
            }
            .onDisappear { Self.visible.removeAll { $0 == id } }
            .onChange(of: model.errorMessage) { present() }
            .alert(message, isPresented: $isPresented) {
                Button("OK", role: .cancel) {}
            }
    }

    /// `model` の文面を受け取って消す。同じ文面の失敗が続いても、次をまた知らせるため。
    private func present() {
        guard Self.visible.last == id, let text = model.errorMessage else { return }
        message = text
        isPresented = true
        model.errorMessage = nil
    }
}
