/// 絵の部品の名前。Lucide の絵の名前と同じ。
/// `g` か `gs` で書いたものだけを、`ios/tools/generate_glyphs.py` が読む。
public struct Glyph: Hashable, Sendable {
    public let name: String

    /// アプリに入れてある絵のすべて。
    public static let all = GlyphShapes.all.keys.map { Glyph(name: $0) }

    /// 24×24 の枠に描く線画。`GlyphPath` で読む形。
    public var shapes: [String] { GlyphShapes.all[name] ?? [] }
}

func g(_ name: String) -> Glyph { Glyph(name: name) }
func gs(_ names: String...) -> [Glyph] { names.map(Glyph.init) }

/// 絵の場面の型。描き方はアプリの側で決める。`key` は、黄色にする部品の番号。
public enum PictureScene: Hashable, Sendable {
    // MARK: 進む

    /// 左から右への3段。
    case flow([Glyph], key: Int)
    /// 確かめてから進む。3つ目は、まだないので破線にする。
    case trial([Glyph], key: Int)
    /// 上下で比べる2つの流れ。`keys` は、行ごとの黄色の番号。-1 は黄色なし。
    case twoFlows([Glyph], [Glyph], keys: [Int])
    /// 枝分かれして戻る流れ。黄色は、いまいる場所。
    case stateFlow([Glyph])
    /// 回り続ける3段と、その中心。
    case cycle(Glyph, [Glyph])

    // MARK: つながる

    /// 中心と、つながる4つ。
    case hub(Glyph, [Glyph])
    /// 2つか3つが、右の1つに集まる。
    case gather([Glyph], Glyph)
    /// 左の1つから、2つか3つに広がる。
    case spread(Glyph, [Glyph])
    /// 左の1つが、右から1つを選んで呼ぶ。
    case call(Glyph, [Glyph], key: Int)
    /// 役割の違う4つが、1つの目標に向かう。
    case team(goal: Glyph, member: Glyph, roles: [Glyph])
    /// 種類の違うものどうしの関係。黄色は、関係の線。
    case relations([Glyph])
    /// たくさんの資料から、1つができる。
    case mass(Glyph, Glyph)

    // MARK: 比べる、重ねる

    /// 左右で比べる2つ。どちらも黄色にし、優劣に見せない。
    case versus(Glyph, Glyph)
    /// 同じ図を、粗く描いたものと細かく描いたもの。
    case blueprints
    /// 大きな1つと、右下の印。
    case pair(Glyph, Glyph)
    /// 下から順に重なる3段。
    case stack([Glyph])
    /// 下ほど数が多い3段。
    case pyramid([Glyph])
    /// 2×2 に並ぶ4種類。
    case cards([Glyph])
    /// 現実と、破線の写し。
    case twin(Glyph)
    /// 湖の上の倉庫。
    case lakehouse(Glyph)
    /// 箱から取り出せないモデル。言葉だけが出入りする。
    case sealed(model: Glyph, lock: Glyph, talk: Glyph)
    /// 画面の中で動くものを、現実に出す。
    case release(screen: Glyph, hero: Glyph)

    // MARK: 文章

    /// 1枚の文書を3つに分ける。
    case split(Glyph)
    /// 文書の分け方の4種類。
    case splitWays
    /// 下にあったものが、一番上に移る。
    case rank(Glyph)
    /// 1つの文と、分けた言葉。
    case tokens([String], key: Int)
    /// 長い文章のうち、一度に見える範囲。
    case window
    /// 人どうしの会話。
    case talk(Glyph)
    /// もっともらしい誤り。
    case falseTalk(Glyph)

    // MARK: 調べる、見張る

    case network
    /// 似たものが近くに集まる。
    case cluster(Glyph)
    /// 近くにあるものを探す。
    case nearby
    /// 一部だけを選んで試す。
    case plan(Glyph)
    /// 試した点から、次に試す場所を決める。
    case nextTrial(Glyph)
    /// 並んだものから1つを見つける。
    case scan(Glyph)
    /// 変化が大きくなる前に気づく。
    case signal(Glyph)
    /// 機械の変化を見て、直す。
    case repair(machine: Glyph, tool: Glyph)
    /// 両側の柵の中を進む。
    case rails(Glyph)
    /// 通った所だけ、地図ができている。
    case explore(Glyph)

    /// 使っている部品。
    public var glyphs: [Glyph] {
        switch self {
        case .flow(let all, _), .trial(let all, _), .stateFlow(let all), .relations(let all),
             .stack(let all), .pyramid(let all), .cards(let all):
            all
        case .twoFlows(let top, let bottom, _): top + bottom
        case .cycle(let one, let others), .hub(let one, let others), .spread(let one, let others),
             .gather(let others, let one), .call(let one, let others, _):
            [one] + others
        case .team(let goal, let member, let roles): [goal, member] + roles
        case .sealed(let model, let lock, let talk): [model, lock, talk]
        case .versus(let a, let b), .mass(let a, let b), .pair(let a, let b), .release(let a, let b),
             .repair(let a, let b):
            [a, b]
        case .twin(let one), .lakehouse(let one), .split(let one), .rank(let one), .talk(let one),
             .falseTalk(let one), .cluster(let one), .plan(let one), .nextTrial(let one), .scan(let one),
             .signal(let one), .rails(let one), .explore(let one):
            [one]
        case .splitWays, .tokens, .window, .network, .nearby, .blueprints: []
        }
    }
}
