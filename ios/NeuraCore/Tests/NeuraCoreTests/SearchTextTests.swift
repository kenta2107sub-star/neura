import Testing
@testable import NeuraCore

@Test(arguments: ["", "本文"], [false, true])
func emptyNeedleIsNeverContained(text: String, wholeWord: Bool) {
    #expect(!SearchText.contains([], in: Array(text.utf8), wholeWord: wholeWord))
}
