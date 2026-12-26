import NeuraCore
import SwiftUI

/// 分野の印。用語の絵と違い、意味の手がかりにならない。
@MainActor
struct FieldEmblem: View {
    let field: TermField

    var body: some View {
        PictureCanvas(scene: nil, emblem: field.glyph, tone: PictureTone(field))
    }
}
