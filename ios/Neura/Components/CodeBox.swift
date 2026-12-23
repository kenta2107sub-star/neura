import SwiftUI
import UIKit

/// コピーできるコード。長い行は横に動かして読む。
struct CodeBox: View {
    let text: String
    var language: String?
    /// UI テストで探すための名前。
    var copyID = "copy-code"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if let language { Text(verbatim: language).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                CopyButton(text: text).accessibilityIdentifier(copyID)
            }
            ScrollView(.horizontal) {
                Text(verbatim: text)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, 12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct CopyButton: View {
    let text: String
    @State private var copyCount = 0
    @State private var isCopied = false

    private static let copiedMessage = "コピーしました"

    var body: some View {
        Button(action: copy) {
            Label(isCopied ? Self.copiedMessage : "コピー", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                .font(.caption)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .task(id: copyCount) {
            guard isCopied else { return }
            // 続けて押したときは取り消され、最後に押してから数え直す
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            isCopied = false
        }
    }

    private func copy() {
        UIPasteboard.general.string = text
        isCopied = true
        copyCount += 1
        UIAccessibility.post(notification: .announcement, argument: Self.copiedMessage)
    }
}
