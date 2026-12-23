import NeuraCore
import SwiftUI

/// 用語の画面。中身は後の作業で作る。
struct TermDetailView: View {
    let termID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Text("準備中です").navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }

    private var title: String {
        model.terms.first { $0.id == termID }?.name ?? "用語"
    }
}
