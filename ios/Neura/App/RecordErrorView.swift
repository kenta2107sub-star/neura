import SwiftUI

/// 個人の記録を開けないときの画面。
@MainActor
struct RecordErrorView: View {
    let error: any Error
    let retry: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("記録を開けませんでした").font(.title2).bold()
                Text("記録は消していません。もう一度試すか、アプリを開き直してください。")
                Button("もう一度試す") { retry() }.buttonStyle(.borderedProminent)
                Text(error.localizedDescription).font(.footnote).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}
