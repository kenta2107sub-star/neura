import SwiftUI

extension View {
    /// 記事の一覧と記事の画面。iPhone の設定に関係なく、いつも黒い地にする（設計書 8-8）。
    /// 絵を上のバーの後ろまで広げるので、バーの地は消す。文字が重なって読めなくなるのは `topShade()` で防ぐ。
    ///
    /// 開いた先の画面には広げないように、`appDestinations()` より内側に付ける。
    /// `showsBar` は、絵のない画面で、上のバーの地を残すとき。
    @MainActor func articleNight(showsBar: Bool = false) -> some View {
        background(Palette.night)
            .environment(\.colorScheme, .dark)
            .toolbarBackground(Palette.night, for: .navigationBar)
            .toolbarBackground(showsBar ? .visible : .hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar, .tabBar)
            .toolbarBackground(Palette.night, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }

    /// 時刻と上のバーのボタンを読めるように、画面の上の端を暗くする。
    @MainActor func topShade(isShown: Bool = true) -> some View {
        overlay(alignment: .top) {
            GeometryReader { geometry in
                let inset = geometry.safeAreaInsets.top
                BarShade().frame(height: inset + 24).offset(y: -inset)
            }
            .opacity(isShown ? 1 : 0)
            .animation(.easeOut(duration: 0.2), value: isShown)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// 絵の下の方を暗くして、重ねた文字を読めるようにする。
    @MainActor func bottomShade() -> some View {
        overlay { TextShade() }
    }
}

/// 上のバーの後ろの暗い部分。
@MainActor
struct BarShade: View {
    var body: some View {
        LinearGradient(
            colors: [Palette.night.opacity(0.85), Palette.night.opacity(0.5), .clear],
            startPoint: .top, endPoint: .bottom)
    }
}

@MainActor
private struct TextShade: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // とても大きな文字では、文字が絵の上の方まで来るので、全体を暗くする
        let isLarge = typeSize.isAccessibilitySize
        LinearGradient(
            stops: [
                .init(color: Palette.night.opacity(isLarge ? 0.6 : 0), location: isLarge ? 0 : 0.3),
                .init(color: Palette.night.opacity(isLarge ? 0.85 : 0.8), location: isLarge ? 0.5 : 0.7),
                .init(color: Palette.night, location: 1),
            ],
            startPoint: .top, endPoint: .bottom)
    }
}
