import NeuraCore
import SwiftUI
import UIKit

/// コピーできるコード。横に動かして読む。
@MainActor
struct CodeBox: View {
    /// 表示する文字。`CodeLayout` で折り返して分けたもの。
    let text: String
    /// コピーする元の文字。分けたコードの2つ目からは `nil` にして、ボタンを出さない。
    let copyText: String?
    var language: String?
    /// UI テストで探すための名前。
    var copyID = "copy-code"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let copyText {
                HStack {
                    if let language { Text(verbatim: language).font(.caption).foregroundStyle(Palette.note) }
                    Spacer()
                    if HiddenCharacters.contained(in: copyText) {
                        Text("見えない文字を含むため、コピーできません")
                            .font(.caption)
                            .foregroundStyle(Palette.note)
                            .frame(minHeight: 44)
                    } else {
                        CopyButton(text: copyText).accessibilityIdentifier(copyID)
                    }
                }
            }
            ScrollView(.horizontal) {
                Text(verbatim: text)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(.top, copyText == nil ? 14 : 0)
                    .padding(.bottom, 14)
            }
        }
        .padding(.horizontal, 14)
        .background(Palette.box, in: RoundedRectangle(cornerRadius: 16))
    }
}

@MainActor
private struct CopyButton: View {
    let text: String
    @State private var copyCount = 0
    @State private var isCopied = false

    private static let copiedMessage = "コピーしました"
    /// UI テストは操作に時間がかかるので、長く出す。
    private static let feedbackTime: Duration =
        ProcessInfo.processInfo.arguments.contains("-uiTesting") ? .seconds(6) : .seconds(2)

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
            do {
                // すぐに知らせると、ボタンの読み上げに消されることがある
                try await Task.sleep(for: .milliseconds(500))
                UIAccessibility.post(notification: .announcement, argument: Self.copiedMessage)
                try await Task.sleep(for: Self.feedbackTime)
            } catch { return }
            isCopied = false
        }
    }

    private func copy() {
        UIPasteboard.general.string = text
        isCopied = true
        copyCount += 1
    }
}
