import SwiftUI

/// 用語の解説を出すすべての画面に付ける断り書き。
@MainActor
struct AINote: View {
    var body: some View {
        Text("AIが出典をもとに作成").font(.caption).foregroundStyle(Palette.note)
    }
}
