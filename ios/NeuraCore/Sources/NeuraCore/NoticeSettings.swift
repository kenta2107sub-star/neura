import Foundation
import Observation

public enum NoticeProblem: Sendable {
    /// iOS の設定で、通知が許可されていない。
    case denied
    /// 許可か、宛先の取得に失敗した。
    case failed
}

/// 記事が届いたときの通知の設定。学習の記録ではないので、`UserDefaults` に保存する。
@MainActor @Observable public final class NoticeSettings {
    public enum AddressState: Sendable {
        /// まだ一度もコピーしていない。
        case new
        /// 前にコピーした宛先と違う。登録し直さないと届かない。
        case changed
        /// コピーした宛先と同じ。
        case copied
    }

    public private(set) var isEnabled: Bool
    public private(set) var problem: NoticeProblem?
    /// この iPhone の宛先。取得できるまで `nil`。
    public private(set) var address: String?
    private var copiedAddress: String?

    /// `UserDefaults` に保存する名前。
    public static let key = "deliveryNotice"
    /// 前の版の、毎日の通知の設定。
    public static let oldKey = "dailyReminder"

    /// オフにした回数。許可を求めている間にオフにしたことを知るために使う。
    @ObservationIgnored private var timesDisabled = 0

    private let center: any NoticeCenter
    private let defaults: UserDefaults

    public init(center: any NoticeCenter, defaults: UserDefaults) {
        self.center = center
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: Self.key) ?? [:]
        isEnabled = saved["isEnabled"] as? Bool ?? false
        copiedAddress = saved["copiedAddress"] as? String
        if defaults.object(forKey: Self.oldKey) != nil {
            center.removeDailyReminder()
            defaults.removeObject(forKey: Self.oldKey)
        }
        center.onAddress = { [weak self] in self?.received($0) }
    }

    public var addressState: AddressState {
        guard let copiedAddress else { return .new }
        return copiedAddress == address ? .copied : .changed
    }

    /// 必要なら許可を求めてから、宛先を取得する。戻り値は、オンにできたか。
    @discardableResult public func enable() async -> Bool {
        let request = timesDisabled
        do {
            let isAllowed = try await center.requestPermission()
            guard request == timesDisabled else { return isEnabled }
            guard isAllowed else {
                turnOff()
                problem = .denied
                return false
            }
            problem = nil
            isEnabled = true
            store()
            center.register()
        } catch {
            guard request == timesDisabled else { return isEnabled }
            problem = .failed
        }
        return isEnabled
    }

    public func disable() {
        timesDisabled += 1
        problem = nil
        turnOff()
    }

    /// iOS の設定で許可が変わっていないかを確かめ、宛先を取得し直す。画面に戻るたびに呼ぶ。
    public func check() async {
        let permission = await center.permission()
        if isEnabled {
            if permission == .allowed { center.register() } else { turnOff() }
        }
        if permission == .denied {
            problem = .denied
        } else if problem == .denied {
            problem = nil
        }
    }

    /// コピーする宛先を返し、コピーしたものとして覚える。
    public func copyAddress() -> String? {
        guard let address else { return nil }
        copiedAddress = address
        store()
        return address
    }

    private func received(_ data: Data?) {
        // オフにした後に届いた結果は使わない
        guard isEnabled else { return }
        guard let data else { return problem = .failed }
        address = data.map { String(format: "%02x", $0) }.joined()
        if problem == .failed { problem = nil }
    }

    private func turnOff() {
        center.unregister()
        isEnabled = false
        address = nil
        store()
    }

    private func store() {
        var saved: [String: Any] = ["isEnabled": isEnabled]
        saved["copiedAddress"] = copiedAddress
        defaults.set(saved, forKey: Self.key)
    }
}
