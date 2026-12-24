/// 「めくる」と回答のボタンは同じ場所に出る。続けて押したときの、後の1回を受け付けない。
struct PressGuard {
    static let interval = Duration.milliseconds(400)

    private var last: ContinuousClock.Instant?

    /// 受け付けるなら `true`。受け付けなかった操作では、待つ時間を延ばさない。
    mutating func accepts(at now: ContinuousClock.Instant = .now) -> Bool {
        if let last, last.duration(to: now) < Self.interval { return false }
        last = now
        return true
    }
}
