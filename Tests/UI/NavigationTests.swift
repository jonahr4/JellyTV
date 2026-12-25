import XCTest

@MainActor
final class NavigationTests: XCTestCase {
    private func launch(_ mode: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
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
