import NeuraCore
import Testing

private func compact(_ text: String) -> String {
    String(text.filter { !$0.isWhitespace })
}

@Test func sentencesAreGroupedUpToTheLimit() {
    let sentence = String(repeating: "あ", count: 39) + "。"
    #expect(SentenceSplitter.paragraphs(String(repeating: sentence, count: 5)) == [
        sentence + sentence, sentence + sentence, sentence,
    ])
    #expect(SentenceSplitter.paragraphs("一。二！三？四", limit: 4) == ["一。二！", "三？四"])
}

@Test func longSentenceIsOneParagraph() {
    let long = String(repeating: "あ", count: 200) + "。"
    #expect(SentenceSplitter.paragraphs("短い。" + long + "後。") == ["短い。", long, "後。"])
}

@Test func emptyTextHasNoParagraphs() {
    #expect(SentenceSplitter.paragraphs("").isEmpty)
    #expect(SentenceSplitter.paragraphs(" \n ").isEmpty)
}

@Test(arguments: [
    "（一。二。）三", "(一。二。)三", "（一。二。)三", "「一。二。」と三", "『一。「二。」三。』四", "`一。二。`三", "``一。`二。``三", "[一。二。](u)三",
])
func textInsideBracketsAndCodeIsNotCut(text: String) {
    #expect(SentenceSplitter.paragraphs(text, limit: 1) == [text])
}

/// 太字の途中で分けると、記号が文字として出てしまう。
@Test func boldTextIsNotCut() {
    #expect(SentenceSplitter.paragraphs("**一。二。**三。**四。**", limit: 1) == ["**一。二。**", "三。", "**四。**"])
    #expect(SentenceSplitter.paragraphs("**一。二", limit: 1) == ["**一。", "二"])
}

@Test func unclosedBracketsAndCodeDoNotStopTheCut() {
    #expect(SentenceSplitter.paragraphs("（一。二。", limit: 1) == ["（一。", "二。"])
    #expect(SentenceSplitter.paragraphs("`一。二。", limit: 1) == ["`一。", "二。"])
    #expect(SentenceSplitter.paragraphs("1)一。2)二。", limit: 1) == ["1)一。", "2)二。"])
}

@Test func marksAfterTheEndStayWithTheSentence() {
    #expect(SentenceSplitter.paragraphs("本当！？次。", limit: 1) == ["本当！？", "次。"])
    #expect(SentenceSplitter.paragraphs("一。」二。", limit: 1) == ["一。」", "二。"])
}

@Test func joinedParagraphsAreTheOriginalText() throws {
    for article in try realDigests().flatMap(\.articles) {
        for text in [article.summary, article.body ?? ""] {
            let paragraphs = SentenceSplitter.paragraphs(text)
            #expect(compact(paragraphs.joined()) == compact(text))
            #expect(paragraphs.allSatisfy { !$0.isEmpty })
        }
    }
}
