import SwiftUI

extension View {
    /// 分野の色の画面で、上のバーを同じ色に、下のタブを読みやすい地にする。
    @MainActor func groundBars(_ ground: Color) -> some View {
        toolbarBackground(ground, for: .navigationBar)
            .toolbarBackground(Palette.page, for: .tabBar)
            // 一番下まで動かすとタブの地が消え、分野の色の上に文字が出る
            .toolbarBackground(.visible, for: .tabBar)
    }

    /// 上が分野の色、下が `below` の `ScrollView` の後ろを塗る。画面の端を越えて動かしたときに見える。
    /// 中身の側に塗ると、引き下げたときの更新の印を隠す。中身の上と下にも、それぞれの色を付けて使う。
    @MainActor func groundBackdrop(_ ground: Color, below: Color = Palette.page) -> some View {
        background {
            VStack(spacing: 0) {
                ground
                below
            }
            .ignoresSafeArea()
        }
    }
}
