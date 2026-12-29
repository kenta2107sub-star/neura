import NeuraCore
import SwiftUI

/// 「覚える」を押した後の動き。カードが持ち上がり、同じ分野の棚に収まる。
/// 記録は、出す前に保存してある。少し見せてから自動で閉じ、押すとすぐ閉じる。
@MainActor
struct LearnedMoment: View {
    let term: Term
    let close: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var stage = Stage.waiting
    @Namespace private var space

    private enum Stage {
        /// 出た直後、持ち上がった、棚に収まった。
        case waiting, lifted, placed
    }

    /// 棚に並べる数。これより多い分野では、覚えた用語の近くだけを出す。
    private static let shelfSize = 15

    private var field: TermField { TermField(field: term.field) }

    var body: some View {
        VStack(spacing: 22) {
            card
            count
            // とても大きな文字では、棚を出すと数が画面の外に出る
            if !typeSize.isAccessibilitySize { shelf }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { if !typeSize.isAccessibilitySize { flyingArt } }
        .background { FieldPalette(field).ground.ignoresSafeArea() }
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
        .sensoryFeedback(.success, trigger: stage) { _, new in new == .placed }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(term.name)を覚えました")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("learned-moment")
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            stage = .placed
        } else {
            withAnimation(.spring(duration: 0.35, bounce: 0.35)) { stage = .lifted }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(duration: 0.5, bounce: 0.2)) { stage = .placed }
        }
        // タブを変えると、待つのをやめてすぐ閉じる
        try? await Task.sleep(for: .milliseconds(1900))
        close()
    }

    // MARK: 部品

    private var card: some View {
        let isLifted = stage != .waiting
        return VStack(spacing: 8) {
            TermArt(term: term)
                .aspectRatio(TermArt.ratio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .matchedGeometryEffect(id: Place.card, in: space)
            Text(term.name)
                .font(.title2.weight(.black))
                .foregroundStyle(FieldPalette(field).title)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .multilineTextAlignment(.center)
                .padding(.bottom, 4)
        }
        .padding(9)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(isLifted ? 0.35 : 0.15), radius: 18, y: 12)
        }
        .frame(maxWidth: 236)
        .rotationEffect(.degrees(isLifted && !reduceMotion ? -4 : 0))
        .scaleEffect(isLifted ? 1 : 0.92)
        .padding(.vertical, 34)
        .background { LightRays(field: field).scaleEffect(isLifted ? 1 : 0.7).opacity(isLifted ? 1 : 0) }
    }

    private var count: some View {
        let progress = model.fieldProgress(field)
        return VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(stage == .placed ? progress.collected : max(0, progress.collected - 1))")
                    .font(.system(size: 54, weight: .black))
                    .contentTransition(.numericText())
                Text("/ \(progress.total)").font(.title2.bold()).opacity(0.75)
            }
            Label("明日、復習に出ます", systemImage: "calendar").font(.callout.bold())
        }
        .foregroundStyle(Palette.ink)
    }

    private var shelf: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(shelfTerms) { item in
                let isNew = item.id == term.id
                let isCollected = !isNew && model.status(of: item.id) != .unlearned
                TermArt(term: item, isShadow: !isCollected)
                    .aspectRatio(TermArt.ratio, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .matchedGeometryEffect(id: isNew ? Place.slot : Place.other(item.id), in: space)
            }
        }
        .padding(14)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 22))
    }

    /// カードから棚へ動く絵。
    private var flyingArt: some View {
        let isPlaced = stage == .placed
        return TermArt(term: term)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color(rgb: PictureTone.key), lineWidth: 4) }
            .scaleEffect(isPlaced ? 1.16 : 1)
            .matchedGeometryEffect(id: isPlaced ? Place.slot : Place.card, in: space, isSource: false)
            .opacity(isPlaced ? 1 : 0)
            .allowsHitTesting(false)
    }

    private enum Place: Hashable {
        case card, slot, other(String)
    }

    private var shelfTerms: [Term] {
        let all = model.glossary.sections(matching: "")
            .filter { TermField(field: $0.field) == field }
            .flatMap(\.terms)
        guard all.count > Self.shelfSize, let index = all.firstIndex(where: { $0.id == term.id }) else { return all }
        let start = min(max(0, index - Self.shelfSize / 2), all.count - Self.shelfSize)
        return Array(all[start..<start + Self.shelfSize])
    }
}

/// カードの後ろに広がる光の線。
@MainActor
private struct LightRays: View {
    let field: TermField
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let base = colorScheme == .dark ? FieldPalette(field).light : Color.white
        Canvas { context, size in
            for index in 0..<20 {
                let angle: Double = Double(index) / 20 * 2 * Double.pi
                let x = CGFloat(cos(angle)), y = CGFloat(sin(angle)), isLong = index % 2 == 0
                let from: CGFloat = isLong ? 0.98 : 1.04, to: CGFloat = from + (isLong ? 0.14 : 0.07)
                func point(_ scale: CGFloat) -> CGPoint {
                    // 斜めの線がカードに隠れず、一番長い線が枠に収まって、下の数字に届かない大きさ
                    CGPoint(x: size.width / 2 + x * size.width * 0.435 * scale,
                            y: size.height / 2 + y * size.height * 0.395 * scale)
                }
                var ray = Path()
                ray.move(to: point(from))
                ray.addLine(to: point(to))
                context.stroke(
                    ray, with: .color(index % 4 == 0 ? Color(rgb: PictureTone.key) : base),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
        }
        // 線は枠の外まで伸びるので、切れないように広げておく
        .padding(.horizontal, -72)
        .padding(.vertical, -40)
        .accessibilityHidden(true)
    }
}
