import Foundation
import NeuraCore
import Testing

/// 予約と許可を、アプリの中だけで再現する。
@MainActor private final class FakeCenter: NotificationCenterProtocol {
    var state = ReminderPermission.notAsked
    /// 許可を求める表示で、許可を選ぶか。
    var allows = true
    var requestError: (any Error)?
    var addError: (any Error)?
    private(set) var requests = 0
    private(set) var pending: [String: DailyNotification] = [:]
    /// 予約の途中で止める。
    var beforeAdd: (@MainActor () async -> Void)?
    /// 予約の有無を答える前に止める。
    var beforePendingAnswer: (@MainActor () async -> Void)?

    func permission() async -> ReminderPermission { state }

    func requestPermission() async throws -> Bool {
        requests += 1
        if let requestError { throw requestError }
        if state == .notAsked { state = allows ? .allowed : .denied }
        return state == .allowed
    }

    func add(_ notification: DailyNotification) async throws {
        await beforeAdd?()
        if let addError { throw addError }
        pending[notification.id] = notification
    }

    func isPending(id: String) async -> Bool {
        await beforePendingAnswer?()
        return pending[id] != nil
    }

    func remove(id: String) { pending[id] = nil }

    var times: [ReminderTime] { pending.values.map(\.time) }
}

/// 使い終わったら消す設定の保存先。
@MainActor private func withDefaults(_ body: @MainActor (UserDefaults) async throws -> Void) async throws {
    let name = "neura-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    try await body(defaults)
}

@MainActor @Suite struct ReminderSchedulerTests {
    private let evening = ReminderTime(hour: 19, minute: 30)
    private let morning = ReminderTime(hour: 7, minute: 5)

    @Test func defaultsToOffAt1930() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            #expect(!scheduler.isEnabled)
            #expect(scheduler.time == evening)
            await scheduler.check()
            // 最初から許可を求めない
            #expect(center.requests == 0 && center.pending.isEmpty)
            #expect(scheduler.problem == nil)
        }
    }

    @Test func enablingRequestsPermissionThenSchedulesOneNotification() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            #expect(await scheduler.enable(hour: 19, minute: 30))
            #expect(scheduler.isEnabled)
            #expect(center.requests == 1)
            #expect(Array(center.pending.values) == [DailyNotification(time: evening)])
            let notification = try #require(center.pending.values.first)
            #expect(notification.title == "Neura")
            #expect(notification.body == "今日の用語と記事を確認しましょう")
        }
    }

    @Test func changingTimeReplacesOldNotification() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            await scheduler.enable(hour: 19, minute: 30)
            await scheduler.changeTime(to: morning)
            #expect(center.times == [morning])
            #expect(scheduler.time == morning)
            #expect(scheduler.isEnabled)
        }
    }

    @Test func changingTimeWhileOffOnlyRemembersIt() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            await scheduler.changeTime(to: morning)
            #expect(scheduler.time == morning && !scheduler.isEnabled)
            #expect(center.requests == 0 && center.pending.isEmpty)
        }
    }

    @Test func settingsSurviveRelaunch() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            await ReminderScheduler(center: center, defaults: defaults).enable(hour: 7, minute: 5)
            let relaunched = ReminderScheduler(center: center, defaults: defaults)
            #expect(relaunched.isEnabled && relaunched.time == morning)
            await relaunched.check()
            #expect(relaunched.isEnabled)
            relaunched.disable()
            #expect(center.pending.isEmpty)
            let again = ReminderScheduler(center: center, defaults: defaults)
            #expect(!again.isEnabled && again.time == morning)
        }
    }

    @Test(arguments: [[24, 0], [-1, 0], [7, 60], [7]])
    func damagedTimeBecomesTheStandard(values: [Int]) async throws {
        try await withDefaults { defaults in
            defaults.set(
                Dictionary(uniqueKeysWithValues: zip(["hour", "minute"], values)), forKey: ReminderScheduler.key)
            #expect(ReminderScheduler(center: FakeCenter(), defaults: defaults).time == evening)
        }
    }

    @Test func deniedPermissionStaysOff() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            center.allows = false
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            #expect(await scheduler.enable(hour: 19, minute: 30) == false)
            #expect(!scheduler.isEnabled)
            #expect(scheduler.problem == .denied)
            #expect(center.pending.isEmpty)
        }
    }

    /// iOS の設定で、後から通知を切ったとき。
    @Test func revokedPermissionTurnsOff() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            await scheduler.enable(hour: 7, minute: 5)
            center.state = .denied
            await scheduler.check()
            #expect(!scheduler.isEnabled)
            #expect(scheduler.problem == .denied)
            #expect(center.pending.isEmpty)
            #expect(!ReminderScheduler(center: center, defaults: defaults).isEnabled)
            // もう一度許可しても、自動ではオンにしない
            center.state = .allowed
            await scheduler.check()
            #expect(!scheduler.isEnabled && scheduler.problem == nil)
            #expect(await scheduler.enable(hour: 7, minute: 5))
        }
    }

    /// 端末の移行などで予約だけが消えても、設定はオンのまま残る。
    @Test func missingNotificationIsAddedAgain() async throws {
        try await withDefaults { defaults in
            await ReminderScheduler(center: FakeCenter(), defaults: defaults).enable(hour: 7, minute: 5)
            let center = FakeCenter()
            center.state = .allowed
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            await scheduler.check()
            #expect(center.times == [morning])
            #expect(scheduler.isEnabled && scheduler.time == morning && scheduler.problem == nil)

            // 予約があれば、何もしない
            center.addError = CocoaError(.featureUnsupported)
            await scheduler.check()
            #expect(scheduler.problem == nil)

            // オフなら予約しない
            center.addError = nil
            scheduler.disable()
            await scheduler.check()
            #expect(center.pending.isEmpty)
        }
    }

    @Test func turningOffDuringTheCheckLeavesNothing() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            await scheduler.enable(hour: 7, minute: 5)
            center.remove(id: DailyNotification(time: morning).id)
            center.beforePendingAnswer = { scheduler.disable() }
            await scheduler.check()
            #expect(!scheduler.isEnabled && center.pending.isEmpty)
        }
    }

    @Test func failureKeepsThePreviousNotification() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            center.requestError = CocoaError(.featureUnsupported)
            #expect(await scheduler.enable(hour: 19, minute: 30) == false)
            #expect(scheduler.problem == .failed)
            center.requestError = nil
            await scheduler.enable(hour: 19, minute: 30)
            #expect(scheduler.problem == nil)
            center.addError = CocoaError(.featureUnsupported)
            await scheduler.changeTime(to: morning)
            #expect(scheduler.problem == .failed)
            #expect(scheduler.isEnabled && scheduler.time == evening)
            #expect(center.times == [evening])
        }
    }

    /// 予約している間にオフにしたら、予約を残さない。
    @Test func turningOffWhileSchedulingLeavesNothing() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            center.beforeAdd = { scheduler.disable() }
            #expect(await scheduler.enable(hour: 19, minute: 30) == false)
            #expect(!scheduler.isEnabled && center.pending.isEmpty)
        }
    }

    @Test func lastOfSeveralChangesWins() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center, defaults: defaults)
            center.beforeAdd = {
                center.beforeAdd = nil
                // 予約の途中で、切って、時刻を変えて、またオンにする
                scheduler.disable()
                Task { await scheduler.changeTime(to: ReminderTime(hour: 12, minute: 0)) }
                Task { await scheduler.enable(hour: 7, minute: 5) }
                for _ in 0..<10 { await Task.yield() }
            }
            await scheduler.enable(hour: 19, minute: 30)
            await scheduler.check()
            #expect(scheduler.isEnabled && scheduler.time == morning)
            #expect(center.times == [morning])
        }
    }

    @Test(arguments: ["Asia/Tokyo", "America/New_York", "GMT"])
    func timeConvertsToAPickerDateAndBack(zone: String) throws {
        let zone = try #require(TimeZone(identifier: zone))
        for time in [morning, evening, ReminderTime(hour: 0, minute: 0), ReminderTime(hour: 23, minute: 59)] {
            #expect(ReminderTime(date: time.date(in: zone), timeZone: zone) == time)
        }
    }
}
