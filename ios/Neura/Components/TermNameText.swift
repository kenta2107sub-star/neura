import SwiftUI

/// カードの中の大きな用語名。1行に収まる大きさを先に探し、収まらなければ改行する。
/// 先に改行すると、「Databricks」のような1語が途中で切れるため。
@MainActor
struct TermNameText: View {
    let name: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 60

    var body: some View {
        ViewThatFits(in: .horizontal) {
            text(scale: 1).lineLimit(1)
            text(scale: 0.8).lineLimit(1)
            text(scale: 0.65).lineLimit(1)
            text(scale: 0.55).lineLimit(1)
            text(scale: 0.5).lineLimit(1)
            text(scale: 0.65)
                // とても大きな文字では、3行に収まらない名前がある
                .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
                .minimumScaleFactor(0.5 / 0.65)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func text(scale: CGFloat) -> Text {
        Text(name).font(.system(size: size * scale, weight: .black))
    }
}
