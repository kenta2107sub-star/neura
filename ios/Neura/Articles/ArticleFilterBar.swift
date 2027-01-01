import NeuraCore
import SwiftUI

/// 記事の絞り込み。横に動かして選ぶ。
@MainActor
struct ArticleFilterBar: View {
    @Binding var selection: ArticleFilter

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(ArticleFilter.choices, id: \.self) { filter in
                    FilterChip(title: filter.title, isSelected: filter == selection) { selection = filter }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .background(Palette.night)
    }
}

/// 選んだものは、色のほかに印と太字でも示す。
@MainActor
private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button { select() } label: {
            HStack(spacing: 4) {
                if isSelected { Image(systemName: "checkmark").imageScale(.small) }
                Text(title).fontWeight(isSelected ? .bold : .regular)
            }
            .font(.subheadline)
            .foregroundStyle(isSelected ? Palette.onInk : Palette.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(isSelected ? Palette.ink : Palette.box, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("filter-\(title)")
    }
}
