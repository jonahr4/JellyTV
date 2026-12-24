import XCTest

@MainActor
final class NavigationTests: XCTestCase {
    private func launch(_ mode: String, reset: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        if reset { app.launchEnvironment["JELLYTV_FAKE_RESET"] = "1" }
        app.launchEnvironment["JELLYTV_FAKE"] = mode
        app.launch()
        return app
    }

    func testOpenMovieAndReturnToSameCard() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        capture("home", app)
        let remote = XCUIRemote.shared
        remote.press(.down)
        remote.press(.right)

        let focused = app.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
        XCTAssertTrue(focused.waitForExistence(timeout: 5))
        capture("home-focused", app)
        // Read after the capture's pause. Focus can still be moving before it.
        let title = focused.label
        remote.press(.select)

        let heading = app.staticTexts["detail.title"]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertEqual(heading.label, title)
        capture("movie-detail", app)

        remote.press(.menu)
        XCTAssertTrue(heading.waitForNonExistence(timeout: 5))
        XCTAssertEqual(focused.label, title)
    }

    func testOfflineOffersRetry() {
        let app = launch("offline")
        XCTAssertTrue(app.buttons["Try Again"].waitForExistence(timeout: 20))
        capture("offline", app)
    }

    func testEmptyLibraryExplainsItself() {
        let app = launch("empty")
        XCTAssertTrue(app.staticTexts["No Movies Yet"].waitForExistence(timeout: 20))
        capture("empty", app)
    }

    func testPasswordSignInAndSignOut() {
        let app = launch("signin-waiting", reset: true)
        openCodeScreen(app)
        let remote = XCUIRemote.shared
        let link = app.buttons["Use a Password"]
        for _ in 0..<20 where !link.hasFocus { Thread.sleep(forTimeInterval: 0.5) }
        remote.press(.select)
        XCTAssertTrue(app.textFields["signin.username"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("signin-password", app)
        remote.press(.select)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("sam")
        // The username keyboard's button says next, and opens the password keyboard.
        pressKeyboardButton()
        Thread.sleep(forTimeInterval: 2)
        app.typeText("fake")
        pressKeyboardButton()
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))

        remote.press(.up)
        for _ in 0..<4 { remote.press(.right) }
        XCTAssertTrue(app.buttons["Sign Out"].waitForExistence(timeout: 10))
        capture("settings", app)
        remote.press(.down)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10))
        // The alert starts on Cancel. Give it a moment to take focus.
        Thread.sleep(forTimeInterval: 1)
        remote.press(.right)
        remote.press(.select)
        XCTAssertTrue(app.textFields["signin.address"].waitForExistence(timeout: 10))
    }

    func testSignInSurvivesRelaunch() {
        var app = launch("signin", reset: true)
        openCodeScreen(app)
        capture("signin-code", app)
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 30))

        app.terminate()
        app = launch("signin")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
    }

    private func openCodeScreen(_ app: XCUIApplication) {
        XCTAssertTrue(app.textFields["signin.address"].waitForExistence(timeout: 20))
        capture("signin-address", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("media.test")
        pressKeyboardButton()
        XCTAssertTrue(app.staticTexts["signin.code"].waitForExistence(timeout: 10))
    }

    /// Moves past the letters, numbers, and case rows to the button at the bottom.
    private func pressKeyboardButton() {
        for _ in 0..<4 { XCUIRemote.shared.press(.down) }
        XCUIRemote.shared.press(.select)
    }

    /// `scripts/export-screenshots.py` collects these by name.
    private func capture(_ name: String, _ app: XCUIApplication) {
        // Lets focus and navigation animations finish.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
