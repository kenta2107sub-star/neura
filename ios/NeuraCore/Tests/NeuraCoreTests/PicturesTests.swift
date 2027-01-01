import Foundation
@testable import NeuraCore
import Testing

private func publishedTerms() throws -> [Term] {
    try ContentDecoder.terms(Data(contentsOf: dataDirectory.appendingPathComponent("terms.json")))
}

private let categories: [ArticleCategory?] = [.news, .research, .useCase, .tool, nil]
private let articleScenes: [PictureScene] = categories.flatMap { ArticlePictures.choices(for: $0) }

@Test func everyPublishedTermHasItsOwnPicture() throws {
    let ids = Set(try publishedTerms().filter { $0.origin == .base }.map(\.id))
    #expect(ids.subtracting(TermPicture.all.map(\.id)) == [])
    #expect(Set(TermPicture.all.map(\.scene)).count == TermPicture.all.count)
}

@Test func shortTextsAreShort() throws {
    for picture in TermPicture.all {
        #expect(!picture.short.isEmpty && picture.short.count <= 24, "\(picture.id)")
    }
    for term in try publishedTerms() { #expect(term.brief.count <= term.short.count, "\(term.id)") }
}

@Test func termWithoutPictureKeepsItsOwnShortText() throws {
    let term = try makeTerm("まだ絵のない用語", short: "今の一言の説明")
    #expect(TermPicture.of(term.id) == nil)
    #expect(term.brief == "今の一言の説明")
}

@Test func everyPartHasShapes() {
    let glyphs = (TermPicture.all.map(\.scene) + articleScenes).flatMap(\.glyphs) + TermField.allCases.map(\.glyph)
    for glyph in Set(glyphs) { #expect(!glyph.shapes.isEmpty, "\(glyph.name)") }
    #expect(Set(glyphs.map(\.name)) == Set(GlyphShapes.all.keys))
}

/// 描く側は、始点・直線・3次曲線・閉じる、だけを読む。
@Test func shapesUseOnlyFourCommands() {
    for (name, shapes) in GlyphShapes.all {
        for shape in shapes {
            let parts = shape.split(separator: " ")
            #expect(parts.first == "M", "\(name)")
            #expect(parts.allSatisfy { ["M", "L", "C", "Z"].contains($0) || Double($0) != nil }, "\(name)")
        }
    }
}

@Test func keysAndCaptionsMatchTheParts() {
    for picture in TermPicture.all {
        switch picture.scene {
        case .flow(let all, let key), .trial(let all, let key):
            #expect(all.count == 3 && all.indices.contains(key), "\(picture.id)")
            #expect([0, 3].contains(picture.captions.count), "\(picture.id)")
        case .stack(let all), .pyramid(let all): #expect(all.count == 3, "\(picture.id)")
        case .cards(let all): #expect(all.count == 4, "\(picture.id)")
        case .team(_, _, let roles): #expect(roles.count == 4, "\(picture.id)")
        case .call(_, let all, let key):
            #expect(all.indices.contains(key), "\(picture.id)")
        case .tokens(let words, let key):
            #expect(words.indices.contains(key), "\(picture.id)")
        case .twoFlows(let top, let bottom, let keys):
            #expect(top.count == 3 && bottom.count == 3 && keys.count == 2, "\(picture.id)")
        case .hub(_, let all): #expect(all.count == 4, "\(picture.id)")
        case .cycle(_, let all): #expect(all.count == 3, "\(picture.id)")
        case .stateFlow(let all): #expect(all.count == 4, "\(picture.id)")
        case .relations(let all): #expect(all.count == 5, "\(picture.id)")
        default: #expect(picture.captions.isEmpty, "\(picture.id)")
        }
    }
}

// MARK: - 記事の絵

@Test func titleWithATermUsesThePictureOfTheLongerName() throws {
    let terms = try publishedTerms()
    let library = ArticleLibrary(digests: [
        try makeDigest("2026-12-23", [
            makeArticle("https://example.com/1", title: "グラフRAGで社内の文書を調べる", category: .useCase, importance: 5),
            makeArticle("https://example.com/2", title: "RAGの精度を上げる", category: .useCase, importance: 4),
        ]),
    ])
    let pictures = ArticlePictures(library: library, matcher: TermMatcher(terms: terms))
    #expect(library.articles.map { pictures.scene(for: $0) }
        == [TermPicture.of("graph-rag")?.scene, TermPicture.of("rag")?.scene])
}

@Test func sameDayDoesNotRepeatAPicture() throws {
    let articles = try (0..<4).map {
        try makeArticle("https://example.com/\($0)", title: "同じ題", category: .news)
    }
    let library = ArticleLibrary(digests: [try makeDigest("2026-12-23", articles)])
    let pictures = ArticlePictures(library: library, matcher: TermMatcher(terms: []))
    #expect(Set(library.articles.map { pictures.scene(for: $0) }).count == 4)
}

@Test func realArticlesGetPicturesQuickly() throws {
    let library = ArticleLibrary(digests: try realDigests()), matcher = TermMatcher(terms: try publishedTerms())
    let clock = ContinuousClock(), start = clock.now
    let pictures = ArticlePictures(library: library, matcher: matcher)
    #expect(clock.now - start < .seconds(5))
    // 作り直しても同じ絵になる
    let again = ArticlePictures(library: library, matcher: matcher)
    #expect(library.articles.allSatisfy { pictures.scene(for: $0) == again.scene(for: $0) })
}
