import NeuraCore
import SwiftUI

/// OSS の使い方。README をもとにした内容。
@MainActor
struct OSSGuideView: View {
    let guide: OSSGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("使い方")
            Text(guide.what).textSelection(.enabled)
            if !guide.install.isEmpty || !guide.examples.isEmpty { OSSNote() }
            if !guide.install.isEmpty { OSSInstall(commands: guide.install) }
            if !guide.examples.isEmpty { OSSExamples(examples: guide.examples) }
            OSSSubtitle(text: "ライセンス")
            Text(guide.licenseText)
            Link(destination: guide.sourceURL) {
                Text(guide.repo).frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityIdentifier("open-repository")
        }
    }
}

@MainActor
private struct OSSNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("READMEより")
            Text("実行する前に内容を確認してください")
        }
        .font(.caption)
        .foregroundStyle(Palette.note)
    }
}

@MainActor
private struct OSSInstall: View {
    let commands: [String]

    var body: some View {
        OSSSubtitle(text: "導入")
        ForEach(commands.indices, id: \.self) { index in
            OSSCode(code: commands[index], copyID: "copy-install-\(index)")
        }
    }
}

@MainActor
private struct OSSExamples: View {
    let examples: [OSSExample]

    var body: some View {
        OSSSubtitle(text: "使用例")
        ForEach(examples.indices, id: \.self) { index in
            Text(examples[index].description)
            OSSCode(code: examples[index].code, copyID: "copy-example-\(index)")
        }
    }
}

@MainActor
private struct OSSCode: View {
    let code: String
    let copyID: String

    var body: some View {
        let parts = CodeLayout.parts(of: code)
        ForEach(parts.indices, id: \.self) { index in
            CodeBox(text: parts[index], copyText: index == 0 ? code : nil, copyID: copyID)
        }
    }
}

@MainActor
private struct OSSSubtitle: View {
    let text: String

    var body: some View {
        Text(text).font(.headline).accessibilityAddTraits(.isHeader)
    }
}
