import XCTest

/// Walks through the demo library for App Store pictures and the preview video. `make store` runs these.
@MainActor
final class StoreTests: XCTestCase {
    private let remote = XCUIRemote.shared

    private func launchDemo() throws -> XCUIApplication {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE"] != nil, "Only for make store")
        continueAfterFailure = false
        let app = XCUIApplication()
        // The demo never talks to a server, so nobody's real library can end up in a picture.
        app.launchEnvironment["JELLYTV_FAKE"] = "demo"
        app.launch()
        XCTAssertTrue(app.staticTexts["Because You Watched Night Ferry"].waitForExistence(timeout: 30) || app.staticTexts["Continue Watching"].exists)
        Thread.sleep(forTimeInterval: 2)
        return app
    }

    func testPictures() throws {
        let app = try launchDemo()
        focus("Night Ferry", app)
        capture("store-home", app)

        focus("Harbor Lights", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Version"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("store-movie", app)
        remote.press(.right)
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 1)
        capture("store-version", app)
        remote.press(.menu)
        Thread.sleep(forTimeInterval: 1)
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        capture("store-related", app)
    }

    func testTabs() throws {
        let app = try launchDemo()
        remote.press(.up)
        remote.press(.right)
        XCTAssertTrue(app.buttons["The Understudy"].waitForExistence(timeout: 10))
        focus("Paper Lanterns", app)
        capture("store-movies", app)

        for _ in 0..<3 { remote.press(.up) }
        remote.press(.right)
        XCTAssertTrue(app.buttons["Saltwater County"].waitForExistence(timeout: 10))
        focus("The Cartographers", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["1. New Ink"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("store-show", app)
        remote.press(.down)
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        capture("store-episodes", app)
    }

    func testPlayer() throws {
        let app = try launchDemo()
        focus("Small Hours", app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["detail.episode"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 12)
        remote.press(.playPause)
        Thread.sleep(forTimeInterval: 1)
        capture("store-player", app)
        remote.press(.playPause)
        Thread.sleep(forTimeInterval: 24)
        capture("store-next-episode", app)
    }

    /// Prints the time of each moment, so `scripts/make-preview.swift` can cut the recording.
    func testPreview() throws {
        let app = try launchDemo()
        focus("The Salt Road", app)
        Thread.sleep(forTimeInterval: 1)
        mark("home")
        for _ in 0..<3 { press(.right, 0.8) }
        press(.down, 1)
        press(.down, 1)
        for _ in 0..<2 { press(.right, 0.7) }
        mark("home-end")
        focus("Harbor Lights", app)
        Thread.sleep(forTimeInterval: 1)
        mark("movie")
        press(.select, 2.6)
        press(.down, 1.1)
        press(.right, 0.7)
        press(.right, 0.7)
        press(.down, 1.3)
        mark("movie-end")
        press(.menu, 2)
        for _ in 0..<6 { press(.up, 0.4) }
        press(.right, 0.8)
        press(.right, 1.5)
        focus("The Cartographers", app)
        Thread.sleep(forTimeInterval: 0.6)
        mark("show")
        press(.select, 2.4)
        press(.down, 0.9)
        press(.down, 1)
        press(.right, 0.7)
        press(.right, 1)
        mark("show-end")
        for _ in 0..<2 { press(.up, 0.9) }
        mark("play")
        press(.select, 7)
        mark("play-end")
    }

    private func press(_ button: XCUIRemote.Button, _ pause: TimeInterval) {
        remote.press(button)
        Thread.sleep(forTimeInterval: pause)
    }

    private func mark(_ name: String) {
        let line = "\(name) \(Date.now.timeIntervalSince1970)\n"
        let attachment = XCTAttachment(string: line)
        attachment.name = "mark-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
