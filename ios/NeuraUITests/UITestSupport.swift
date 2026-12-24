import XCTest

/// CI のシミュレーターは遅いことがあるため、長めに待つ。
let uiTimeout: TimeInterval = 30

extension XCUIApplication {
    /// 固定のデータと日時（12月23日 12:00）で起動する。起動中のアプリは終了する。
    /// `keepsData` なら、前の起動で保存した記録と内容を使う。`daysLater` は、何日後の日付にするか。
    @MainActor
    static func launch(scene: String, daysLater: Int = 0, keepsData: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", scene, "-uiTestingDay", String(daysLater)]
        if keepsData { app.launchArguments.append("-uiTestingKeepsData") }
        app.launch()
        return app
    }

    /// 画面下のタブ。iOS の版によって、タブバーの中に見つからないことがある。
    @MainActor
    func tab(_ name: String) -> XCUIElement {
        let inTabBar = tabBars.buttons[name]
        return inTabBar.exists ? inTabBar : buttons[name].firstMatch
    }

    @MainActor
    func goBack() {
        navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
    }

    /// 下に動かしながら、操作できる位置に出るまで探す。
    @MainActor
    func reveal(_ element: XCUIElement) -> Bool {
        for _ in 0..<10 {
            if element.waitForExistence(timeout: 1), element.isHittable { return true }
            swipeUp()
        }
        return element.exists && element.isHittable
    }

    @MainActor
    func wait(seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    func waitUntil(_ condition: () -> Bool) -> Bool {
        let limit = Date().addingTimeInterval(uiTimeout)
        while Date() < limit {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    @MainActor
    func waitUntilGone(_ element: XCUIElement) -> Bool {
        waitUntil { !element.exists }
    }
}
