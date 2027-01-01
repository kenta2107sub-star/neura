import Foundation
import NeuraCore
import Testing

/// 許可と宛先を、アプリの中だけで再現する。
@MainActor private final class FakeCenter: NoticeCenter {
    var onAddress: (@MainActor (Data?) -> Void)?
    var state = NoticePermission.notAsked
    /// 許可を求める表示で、許可を選ぶか。
    var allows = true
    var requestError: (any Error)?
    /// 許可を選ぶ前に止める。
    var beforeAnswer: (@MainActor () -> Void)?
    var address: Data? = Data([0x01, 0xAB])
    private(set) var requests = 0
    private(set) var registrations = 0
    private(set) var unregistrations = 0
    private(set) var removals = 0

    func permission() async -> NoticePermission { state }

    func requestPermission() async throws -> Bool {
        requests += 1
        beforeAnswer?()
        if let requestError { throw requestError }
        if state == .notAsked { state = allows ? .allowed : .denied }
        return state == .allowed
    }

    func register() {
        registrations += 1
        onAddress?(address)
    }

    func unregister() { unregistrations += 1 }
    func removeDailyReminder() { removals += 1 }
}

/// 使い終わったら消す設定の保存先。
@MainActor private func withDefaults(_ body: @MainActor (UserDefaults) async throws -> Void) async throws {
    let name = "neura-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    try await body(defaults)
}

@MainActor @Suite struct NoticeSettingsTests {
    @Test func startsOffWithoutAsking() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let settings = NoticeSettings(center: center, defaults: defaults)
            await settings.check()
            #expect(!settings.isEnabled && settings.address == nil && settings.problem == nil)
            #expect(center.requests == 0 && center.registrations == 0)
        }
    }

    @Test func enablingShowsTheAddress() async throws {
        try await withDefaults { defaults in
            let settings = NoticeSettings(center: FakeCenter(), defaults: defaults)
            #expect(await settings.enable())
            #expect(settings.address == "01ab")
            #expect(settings.addressState == .new)
            #expect(settings.copyAddress() == "01ab")
            #expect(settings.addressState == .copied)
        }
    }

    /// 宛先が変わったら、登録し直すように知らせる。
    @Test func changedAddressIsNoticedAfterRelaunch() async throws {
        try await withDefaults { defaults in
            let first = NoticeSettings(center: FakeCenter(), defaults: defaults)
            await first.enable()
            _ = first.copyAddress()

            let center = FakeCenter()
            center.state = .allowed
            let settings = NoticeSettings(center: center, defaults: defaults)
            #expect(settings.isEnabled)
            await settings.check()
            #expect(settings.addressState == .copied)
            center.address = Data([0xFF])
            await settings.check()
            #expect(settings.address == "ff" && settings.addressState == .changed)
        }
    }

    @Test func deniedPermissionStaysOff() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            center.allows = false
            let settings = NoticeSettings(center: center, defaults: defaults)
            #expect(await settings.enable() == false)
            #expect(!settings.isEnabled && settings.problem == .denied && center.registrations == 0)
        }
    }

    /// iOS の設定で、後から通知を切ったとき。
    @Test func revokedPermissionTurnsOff() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let settings = NoticeSettings(center: center, defaults: defaults)
            await settings.enable()
            center.state = .denied
            await settings.check()
            #expect(!settings.isEnabled && settings.address == nil && settings.problem == .denied)
            #expect(!NoticeSettings(center: center, defaults: defaults).isEnabled)
            // もう一度許可しても、自動ではオンにしない
            center.state = .allowed
            await settings.check()
            #expect(!settings.isEnabled && settings.problem == nil)
        }
    }

    @Test func failedAddressIsShownAndRecovers() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            center.address = nil
            let settings = NoticeSettings(center: center, defaults: defaults)
            #expect(await settings.enable())
            #expect(settings.address == nil && settings.problem == .failed)
            center.address = Data([0x02])
            await settings.check()
            #expect(settings.address == "02" && settings.problem == nil)
        }
    }

    @Test func failedRequestKeepsItOff() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            center.requestError = CocoaError(.featureUnsupported)
            let settings = NoticeSettings(center: center, defaults: defaults)
            #expect(await settings.enable() == false)
            #expect(settings.problem == .failed)
        }
    }

    @Test func turningOffWhileAskingWins() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let settings = NoticeSettings(center: center, defaults: defaults)
            center.beforeAnswer = { settings.disable() }
            #expect(await settings.enable() == false)
            #expect(!settings.isEnabled && center.registrations == 0)
        }
    }

    @Test func addressAfterTurningOffIsIgnored() async throws {
        try await withDefaults { defaults in
            let center = FakeCenter()
            let settings = NoticeSettings(center: center, defaults: defaults)
            await settings.enable()
            settings.disable()
            center.onAddress?(Data([0x03]))
            #expect(settings.address == nil && center.unregistrations == 1)
        }
    }

    /// 前の版の毎日の通知は、1回だけ消す。
    @Test func oldDailyReminderIsRemovedOnce() async throws {
        try await withDefaults { defaults in
            defaults.set(["isEnabled": true, "hour": 19, "minute": 30], forKey: NoticeSettings.oldKey)
            let center = FakeCenter()
            let settings = NoticeSettings(center: center, defaults: defaults)
            // 届け方が違うので、オンの設定は引き継がない
            #expect(center.removals == 1 && !settings.isEnabled)
            _ = NoticeSettings(center: center, defaults: defaults)
            #expect(center.removals == 1)
        }
    }
}
