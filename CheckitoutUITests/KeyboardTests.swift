// Pads played from a hardware keyboard: 1234 / QWER / ASDF / ZXCV, laid out like the board.

import XCTest

@MainActor
final class KeyboardTests: XCTestCase {
    private let keys = "1234qwerasdfzxcv".map(String.init)

    override func setUp() async throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Reads a log the app writes on the host, so simulator only")
        #endif
    }

    /// The tap-latency probe logs every pad that sounds, which nothing on screen shows.
    func testEachKeyPlaysItsPadOnce() throws {
        for playsOnTouch in ["NO", "YES"] {
            let scenario = "keyboard-\(playsOnTouch)"
            let log = URL.temporaryDirectory.appending(path: "\(scenario).json")
            try? FileManager.default.removeItem(at: log)

            let app = XCUIApplication()
            app.launchArguments = ["-perf-tap-bench", "-playOnTouchDown", playsOnTouch, "-whatsNewSeenVersion", "9999"]
            app.launchEnvironment["PERF_TAP_BENCH_OUT"] = URL.temporaryDirectory.path
            app.launchEnvironment["PERF_TAP_BENCH_SCENARIO"] = scenario
            app.launch()
            XCTAssertTrue(app.buttons["pad-0"].waitForExistence(timeout: 30))
            // Let the board prepare its players before the first key.
            Thread.sleep(forTimeInterval: 1.5)

            for key in keys { app.typeKey(key, modifierFlags: []) }
            Thread.sleep(forTimeInterval: 1)
            app.terminate()

            let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: log)) as? [String: Any])
            let events = try XCTUnwrap(root["events"] as? [[String: Any]])
            let played = events.filter { $0["kind"] as? String == "play" }.compactMap { $0["slot"] as? Int }
            XCTAssertEqual(played, Array(0..<16), "play on touch: \(playsOnTouch)")
        }
    }

    func testKeyAssignsTheSelectedSoundInEditMode() throws {
        let app = launchFixture()
        app.segmentedControls["modePicker"].buttons.element(boundBy: 1).tap()
        let list = app.collectionViews["soundList"]
        let laugh = list.staticTexts["笑い声"]
        for _ in 0..<5 where !laugh.isHittable { list.swipeUp() }
        laugh.tap()

        app.typeKey("q", modifierFlags: [])
        let assigned = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", "笑い声"), object: app.buttons["pad-4"])
        XCTAssertEqual(XCTWaiter.wait(for: [assigned], timeout: 5), .completed)
    }

    func testNameFieldStillTakesTheKeys() throws {
        let app = launchFixture()
        app.buttons["recordButton"].tap()
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()

        app.typeKey("1", modifierFlags: [])
        let typed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "1"), object: name)
        XCTAssertEqual(XCTWaiter.wait(for: [typed], timeout: 5), .completed)
    }

    private func launchFixture() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-ephemeral-store", "-uitest-screenshot-fixture", "-whatsNewSeenVersion", "9999",
                               "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        XCTAssertTrue(app.segmentedControls["modePicker"].waitForExistence(timeout: 30))
        return app
    }
}
