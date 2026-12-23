import Foundation
import Observation

public enum ReminderProblem: Sendable {
    /// iOS の設定で、通知が許可されていない。
    case denied
    /// 許可か予約の処理に失敗した。
    case failed
}

/// 毎日の通知の設定。学習の記録ではないので、`UserDefaults` に保存する。
@MainActor @Observable public final class ReminderScheduler {
    public private(set) var isEnabled: Bool
    public private(set) var time: ReminderTime
    public private(set) var problem: ReminderProblem?

    /// `UserDefaults` に保存する名前。
    public static let key = "dailyReminder"

    /// 予約の変更は、前の変更が終わってから行う。
    @ObservationIgnored private var lastWork: Task<Void, Never>?
    /// オフにした回数。オフにする前に始まった予約を、取り消すために使う。
    @ObservationIgnored private var timesDisabled = 0

    private let center: any NotificationCenterProtocol
    private let defaults: UserDefaults

    public init(center: any NotificationCenterProtocol, defaults: UserDefaults) {
        self.center = center
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: Self.key) ?? [:]
        isEnabled = saved["isEnabled"] as? Bool ?? false
        if let hour = saved["hour"] as? Int, let minute = saved["minute"] as? Int,
           (0..<24).contains(hour), (0..<60).contains(minute) {
            time = ReminderTime(hour: hour, minute: minute)
        } else {
            time = .standard
        }
    }

    /// 必要なら許可を求めてから予約する。戻り値は、オンにできたか。
    @discardableResult public func enable(hour: Int, minute: Int) async -> Bool {
        let request = timesDisabled
        await run { await self.schedule(ReminderTime(hour: hour, minute: minute), request: request) }
        return isEnabled
    }

    public func disable() {
        timesDisabled += 1
        turnOff()
    }

    /// オフのときは、時刻だけを覚える。
    public func changeTime(to time: ReminderTime) async {
        let request = timesDisabled
        await run {
            if self.isEnabled {
                await self.schedule(time, request: request)
            } else {
                self.store(isEnabled: false, time: time)
            }
        }
    }

    /// iOS の設定で許可が変わっていないかと、予約が残っているかを確かめる。画面に戻るたびに呼ぶ。
    public func check() async {
        await run {
            let request = self.timesDisabled
            let permission = await self.center.permission()
            if self.isEnabled, permission != .allowed { self.turnOff() }
            if self.isEnabled, await !self.center.isPending(id: DailyNotification(time: self.time).id) {
                await self.schedule(self.time, request: request)
            }
            if permission == .denied {
                self.problem = .denied
            } else if self.problem == .denied {
                self.problem = nil
            }
        }
    }

    private func schedule(_ time: ReminderTime, request: Int) async {
        guard request == timesDisabled else { return }
        do {
            let isAllowed = try await center.requestPermission()
            guard request == timesDisabled else { return }
            guard isAllowed else {
                turnOff()
                problem = .denied
                return
            }
            let notification = DailyNotification(time: time)
            try await center.add(notification)
            guard request == timesDisabled else { return center.remove(id: notification.id) }
            problem = nil
            store(isEnabled: true, time: time)
        } catch {
            // 前の予約は残っているので、設定も変えない
            problem = .failed
        }
    }

    private func turnOff() {
        center.remove(id: DailyNotification(time: time).id)
        store(isEnabled: false, time: time)
    }

    private func store(isEnabled: Bool, time: ReminderTime) {
        self.isEnabled = isEnabled
        self.time = time
        defaults.set(["isEnabled": isEnabled, "hour": time.hour, "minute": time.minute], forKey: Self.key)
    }

    private func run(_ work: @escaping @MainActor () async -> Void) async {
        let previous = lastWork
        let task = Task {
            await previous?.value
            await work()
        }
        lastWork = task
        await task.value
    }
}
