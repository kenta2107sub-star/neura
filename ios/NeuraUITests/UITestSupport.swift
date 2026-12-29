import XCTest

/// CI のシミュレーターは遅いことがあるため、長めに待つ。
let uiTimeout: TimeInterval = 30

extension XCUIApplication {
    /// 固定のデータと日時（12月23日 12:00）で起動する。起動中のアプリは終了する。
    /// `keepsData` なら、前の起動で保存した記録と内容を使う。`daysLater` は、何日後の日付にするか。
    /// `textSize` は、iOS の文字サイズの設定の名前（`UICTContentSizeCategory…`）。
    @MainActor
    static func launch(
        scene: String, daysLater: Int = 0, keepsData: Bool = false, textSize: String? = nil
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", scene, "-uiTestingDay", String(daysLater)]
        if keepsData { app.launchArguments.append("-uiTestingKeepsData") }
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
        return app
    }

    /// 画面下のタブ。iOS の版によって、タブバーの中に見つからないことがある。
    @MainActor
    func tab(_ name: String) -> XCUIElement {
        let inTabBar = tabBars.buttons[name]
        return inTabBar.exists ? inTabBar : buttons[name].firstMatch
    }

    /// 「今日」の、復習が終わった後の行。
    @MainActor
    var reviewFinished: XCUIElement { descendants(matching: .any)["review-finished"].firstMatch }

    /// 「覚える」を押し、カードが棚に収まる動きが閉じるまで待つ。
    @MainActor
    func learnTodaysTerm() {
        buttons["覚える"].tap()
        XCTAssertTrue(staticTexts["明日、復習に出ます"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(waitUntilGone(descendants(matching: .any)["learned-moment"].firstMatch))
    }

    @MainActor
    func goBack() {
        navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
    }

    /// 下に動かしながら、操作できる位置に出るまで探す。
    @MainActor
    func reveal(_ element: XCUIElement) -> Bool {
        for _ in 0..<20 {
            if element.waitForExistence(timeout: 1), element.isHittable { return true }
            drag(from: 0.7, to: 0.35)
        }
        return element.exists && element.isHittable
    }

    /// 縦に動かす。位置は、画面の高さを1とした割合。払う操作と違い、指を離した後に動き続けないので、通り過ぎない。
    @MainActor
    func drag(from start: CGFloat, to end: CGFloat) {
        coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start)).press(
            forDuration: 0.05, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)),
            withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    /// 「今日」の背景が暗いか。背景だけが出る、画面の左端の1点で調べる。
    @MainActor
    var isScreenDark: Bool {
        guard let image = XCUIScreen.main.screenshot().image.cgImage,
              let point = image.cropping(to: CGRect(x: 2, y: image.height / 3, width: 1, height: 1))
        else { return false }
        var rgba = [UInt8](repeating: 255, count: 4)
        let context = CGContext(
            data: &rgba, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(point, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return rgba[0..<3].reduce(0) { $0 + Int($1) } < 300
    }

    /// 左上の時刻が白いか。濃い地の画面で使う。
    @MainActor
    var isClockWhite: Bool {
        let dots = clockDots
        return dots.white > dots.black
    }

    /// 左上の時刻のまわりの、白い点と黒い点の数。
    @MainActor
    var clockDots: (white: Int, black: Int) {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return (0, 0) }
        let scale = CGFloat(image.width) / frame.width
        let area = CGRect(x: 40 * scale, y: 12 * scale, width: 90 * scale, height: 38 * scale)
        guard let clock = image.cropping(to: area) else { return (0, 0) }
        let (width, height) = (clock.width, clock.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
            .draw(clock, in: CGRect(x: 0, y: 0, width: width, height: height))
        var white = 0, black = 0
        for start in stride(from: 0, to: pixels.count, by: 4) {
            let color = pixels[start..<start + 3]
            if color.allSatisfy({ $0 > 230 }) { white += 1 }
            if color.allSatisfy({ $0 < 30 }) { black += 1 }
        }
        return (white, black)
    }

    @MainActor
    func wait(seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    func waitUntil(timeout: TimeInterval = uiTimeout, _ condition: () -> Bool) -> Bool {
        let limit = Date().addingTimeInterval(timeout)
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
