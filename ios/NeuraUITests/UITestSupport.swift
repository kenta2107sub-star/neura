import XCTest

/// CI のシミュレーターは遅いことがあるため、長めに待つ。
let uiTimeout: TimeInterval = 30

extension XCUIApplication {
    /// 固定のデータと日時で起動する。
    @MainActor
    static func launch(scene: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", scene]
        app.launch()
        return app
    }

    /// 画面下のタブ。iOS の版によって、タブバーの中に見つからないことがある。
    @MainActor
    func tab(_ name: String) -> XCUIElement {
        let inTabBar = tabBars.buttons[name]
        return inTabBar.exists ? inTabBar : buttons[name].firstMatch
    }
}
