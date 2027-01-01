/// 記事の絵。タイトルに出る用語の絵か、分類ごとの絵。
public struct ArticlePictures: Sendable {
    private let scenes: [String: PictureScene]

    init() { scenes = [:] }

    /// 同じ日の中で、同じ絵が並ばないように決める。記事が同じなら、いつも同じ絵になる。
    public init(library: ArticleLibrary, matcher: TermMatcher) {
        var scenes: [String: PictureScene] = [:]
        for issue in library.issues {
            var used = Set<PictureScene>()
            for item in [issue.cover] + issue.others {
                let scene = Self.termScene(in: item.article.title, matcher: matcher, except: used)
                    ?? Self.categoryScene(for: item.article, except: used)
                used.insert(scene)
                scenes[item.id] = scene
            }
        }
        self.scenes = scenes
    }

    public func scene(for article: LibraryArticle) -> PictureScene {
        scenes[article.id] ?? Self.categoryScene(for: article.article, except: [])
    }

    /// タイトルで先に出る用語の絵。
    private static func termScene(
        in title: String, matcher: TermMatcher, except used: Set<PictureScene>
    ) -> PictureScene? {
        matcher.firstMentions(in: [title]).first?
            .sorted { $0.range.lowerBound < $1.range.lowerBound }
            .compactMap { TermPicture.of($0.termID)?.scene }
            .first { !used.contains($0) }
    }

    /// 分類の絵のうち、タイトルで決まる1枚。使ってあれば次の絵にし、すべて使ってあれば重なってもよい。
    private static func categoryScene(for article: Article, except used: Set<PictureScene>) -> PictureScene {
        let choices = Self.choices(for: article.category)
        let first = Int(seed(for: article.title) % UInt64(choices.count))
        let order = choices.indices.map { choices[(first + $0) % choices.count] }
        return order.first { !used.contains($0) } ?? order[0]
    }

    /// タイトルから決まる数。`Hasher` は起動するたびに値が変わるので使わない。
    static func seed(for title: String) -> UInt64 {
        title.unicodeScalars.reduce(7) { $0 &* 31 &+ UInt64($1.value) }
    }

    static func choices(for category: ArticleCategory?) -> [PictureScene] {
        switch category {
        case .news: news
        case .research: research
        case .useCase: useCases
        case .tool: tools
        case nil: others
        }
    }

    private static let news: [PictureScene] = [
        .pair(g("newspaper"), g("zap")),
        .spread(g("megaphone"), gs("user", "building", "smartphone")),
        .flow(gs("building", "rocket", "globe"), key: 1),
        .hub(g("globe"), gs("newspaper", "building", "users", "chart-line")),
    ]
    private static let research: [PictureScene] = [
        .pair(g("atom"), g("flask-conical")),
        .flow(gs("book-open", "microscope", "lightbulb"), key: 1),
        .gather(gs("flask-conical", "chart-line", "book-open"), g("lightbulb")),
        .pair(g("microscope"), g("star")),
    ]
    private static let useCases: [PictureScene] = [
        .pair(g("handshake"), g("circle-check")),
        .flow(gs("clipboard-list", "bot", "file-check"), key: 1),
        .hub(g("lightbulb"), gs("users", "building", "monitor", "smartphone")),
        .gather(gs("user", "bot"), g("trophy")),
    ]
    private static let tools: [PictureScene] = [
        .hub(g("terminal"), gs("code", "bot", "folder", "monitor")),
        .pair(g("blocks"), g("wrench")),
        .flow(gs("package-open", "wrench", "rocket"), key: 1),
        .spread(g("cog"), gs("code", "file-text", "chart-line")),
    ]
    private static let others: [PictureScene] = [
        .pair(g("file-text"), g("star")), .pair(g("book-open"), g("bookmark")),
    ]
}
