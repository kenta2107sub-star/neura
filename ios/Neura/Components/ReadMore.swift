import SwiftUI

/// 押すと開く、長い文章。見出しは、横いっぱいの1つのボタンにする。
@MainActor
struct ReadMore<Content: View>: View {
    private let title: String
    private let content: Content
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "text.alignleft").accessibilityHidden(true)
                    Text(title)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .foregroundStyle(Palette.note)
                        .accessibilityHidden(true)
                }
                .font(.body.bold())
                .foregroundStyle(Palette.ink)
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "開いています" : "閉じています")
            .accessibilityIdentifier("read-more")
            if isOpen {
                content
                    .padding(EdgeInsets(top: 2, leading: 16, bottom: 18, trailing: 16))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Palette.box, in: RoundedRectangle(cornerRadius: 16))
    }
}
