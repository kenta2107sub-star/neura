import SwiftUI

/// 記事や用語の画面の中の見出し。
@MainActor
struct SectionTitle: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.title3)
            .bold()
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}
