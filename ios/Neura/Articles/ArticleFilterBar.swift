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
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
        .background(.bar)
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
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(fill, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("filter-\(title)")
    }

    private var fill: Color {
        isSelected ? Color.accentColor.opacity(0.25) : Color(uiColor: .secondarySystemFill)
    }
}
