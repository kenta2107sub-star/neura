import Foundation
import NeuraCore
import Testing

private func library(_ importance: [Int]) throws -> ArticleLibrary {
    try ArticleLibrary(digests: [
        makeDigest("2026-12-22", [makeArticle("https://example.com/old", title: "前の日")]),
        makeDigest("2026-12-23", importance.enumerated().map { index, value in
            try makeArticle("https://example.com/\(index)", title: "\(index)", importance: value)
        }),
    ])
}

@Test func mostImportantArticleIsTheCover() throws {
    let issues = try library([3, 5, 4, 5]).issues
    #expect(issues.map(\.day.description) == ["2026-12-23", "2026-12-22"])
    // 重要度が同じなら、元の並びで先のもの
    #expect(issues[0].cover.article.title == "1")
    #expect(issues[0].others.map(\.article.title) == ["3", "2", "0"])
    #expect(issues[1].others.isEmpty)
}

@Test func issueShowsWeekdayAndCount() throws {
    let issues = try library([3, 5]).issues
    #expect(issues.map(\.countText) == ["水曜の2本", "火曜の1本"])
    #expect(issues[0].day.dateText(today: issues[0].day) == "12月23日")
}

@Test func emptyLibraryHasNoIssues() {
    #expect(ArticleLibrary(digests: []).issues.isEmpty)
}

@Test(arguments: [
    (["短くなった", "時間が約60%減り、3倍速い"], 1, "60%"), (["$13で動く"], 0, "$13"),
])
func keyFigureIsTheFirstNumber(points: [String], index: Int, number: String) throws {
    let figure = try makeArticle("https://example.com/1", keyPoints: points).keyFigure
    #expect(figure?.index == index && figure?.number == number)
}

@Test func articleWithoutNumbersHasNoKeyFigure() throws {
    #expect(try makeArticle("https://example.com/1", keyPoints: ["2026年に13行で書いた"]).keyFigure == nil)
}
