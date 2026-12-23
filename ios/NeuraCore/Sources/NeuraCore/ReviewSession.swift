/// 「今日」の復習の欄に出すこと。
public enum ReviewSummary: Sendable, Equatable {
    /// 今日の残りの語数。
    case due(Int)
    /// 今日の分は終わった。`next` は次に復習がある日の文面。
    case finished(next: String?)
    /// 復習に加えた用語がない。
    case nothingAdded
}

/// 復習の画面で、どの用語の答えを見ているか。
///
/// 出す用語は、いつも `AppModel` の残りの復習から決める。そのため、途中で閉じても続きから始まり、
/// 日付が変わったり用語が消えたりしても、残っている用語だけを出す。
public struct ReviewSession: Sendable {
    private var revealedID: String?

    public init() {}

    /// いま出す用語。答えを見ている用語は、順番が変わっても出し続ける。
    @MainActor public func current(in model: AppModel) -> Term? {
        let queue = model.reviewQueue
        return queue.first { $0.id == revealedID } ?? queue.first
    }

    public func isRevealed(_ termID: String) -> Bool {
        revealedID == termID
    }

    public mutating func reveal(_ termID: String) {
        revealedID = termID
    }

    /// 答えを見ている用語への回答だけを保存する。続けて押しても、次の用語には回答しない。
    @MainActor public mutating func answer(_ answer: ReviewAnswer, for termID: String, in model: AppModel) {
        guard revealedID == termID, current(in: model)?.id == termID else { return }
        model.answer(answer, for: termID)
        // 保存できなければ用語が残るので、同じ答えを出したままにする
        if current(in: model)?.id != termID { revealedID = nil }
    }
}
