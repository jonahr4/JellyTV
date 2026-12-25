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

    func testPlayAndReturn() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        focus("The Salt Road", app)
        remote.press(.select)
        let heading = app.staticTexts["detail.title"]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        // The player hides its controls from tests, so this follows focus. Unit tests check that time advances.
        let resume = app.buttons["Resume"]
        Thread.sleep(forTimeInterval: 2)
        capture("player", app)
        XCTAssertFalse(resume.hasFocus)
        XCTAssertFalse(app.staticTexts["Can't Play This Movie"].exists)
        // The first press can just hide the player's controls.
        for _ in 0..<3 where !resume.hasFocus {
            remote.press(.menu)
            Thread.sleep(forTimeInterval: 2)
        }
        XCTAssertTrue(resume.hasFocus)
    }

    func testWatchedMovieJoinsContinueWatching() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        let start = app.buttons["Copper Sky"].firstMatch.frame
        focus("Copper Sky", app)
        remote.press(.select)
        let play = app.buttons["Play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 6)
        let resume = app.buttons["Resume"]
        for _ in 0..<3 where !resume.exists {
            remote.press(.menu)
            Thread.sleep(forTimeInterval: 2)
        }
        XCTAssertTrue(resume.exists)
        XCTAssertTrue(app.buttons["Start Over"].exists)
        remote.press(.menu)
        XCTAssertTrue(resume.waitForNonExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2)
        // It moved up from Recently Added to the row above.
        XCTAssertLessThan(app.buttons["Copper Sky"].firstMatch.frame.midY, start.minY)
    }

    func testChoosingAVersionUpdatesTheMenus() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        focus("The Salt Road", app)
        remote.press(.select)
        let version = app.buttons["Version"]
        XCTAssertTrue(version.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Audio"].exists)
        XCTAssertTrue(app.buttons["Subtitles"].exists)
        Thread.sleep(forTimeInterval: 1)
        // Past Start Over. Menus don't report focus to tests.
        for _ in 0..<2 {
            remote.press(.right)
            Thread.sleep(forTimeInterval: 0.6)
        }
        capture("movie-choices", app)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 1)
        capture("movie-version-menu", app)
        remote.press(.down)
        remote.press(.select)
        // The other version has one audio track, so there is nothing to choose.
        XCTAssertTrue(app.buttons["Audio"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Subtitles"].exists)
    }

    func testMoviePageLeadsToRelatedMoviesAndCast() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        focus("The Salt Road", app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["Related"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        capture("movie-related", app)
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        capture("movie-cast", app)
        let focused = app.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
        XCTAssertTrue(focused.exists)
        let person = focused.label
        remote.press(.select)
        XCTAssertTrue(app.staticTexts[person].waitForExistence(timeout: 10))
        capture("person", app)
        remote.press(.menu)
        XCTAssertTrue(app.staticTexts["Cast"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(focused.label, person)
    }

    func testConnectSeerrAndRequestAMovie() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Requests"].exists)
        let remote = XCUIRemote.shared
        for _ in 0..<3 where !app.buttons["Home"].hasFocus { remote.press(.up) }
        for _ in 0..<4 { remote.press(.right) }
        let seerr = app.descendants(matching: .any)["setting.Seerr"].firstMatch
        XCTAssertTrue(app.descendants(matching: .any)["setting.Quality"].firstMatch.waitForExistence(timeout: 10))
        // Three playback rows, three for Home, then Seerr. Rows don't report focus to tests.
        for _ in 0..<7 {
            remote.press(.down)
            Thread.sleep(forTimeInterval: 0.5)
        }
        remote.press(.select)
        XCTAssertTrue(app.textFields["seerr.address"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("seerr-setup", app)
        // The suggested address is already filled in.
        remote.press(.down)
        Thread.sleep(forTimeInterval: 0.5)
        remote.press(.select)
        XCTAssertTrue(seerr.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)

        for _ in 0..<12 where !app.buttons["Settings"].hasFocus {
            remote.press(.up)
            Thread.sleep(forTimeInterval: 0.4)
        }
        remote.press(.left)
        XCTAssertTrue(app.staticTexts["Popular"].waitForExistence(timeout: 10))
        remote.press(.down)
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        capture("requests", app)
        remote.press(.select)
        let request = app.buttons["Request"]
        XCTAssertTrue(request.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("request-movie", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["On Its Way"].waitForExistence(timeout: 10))
        capture("request-sent", app)
        remote.press(.menu)
        XCTAssertTrue(app.staticTexts["Requested"].waitForExistence(timeout: 10))
    }

    func testUnplayableMovieExplainsItself() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        focus("Harbor Lights", app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["detail.title"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["Can't Play This Movie"].waitForExistence(timeout: 20))
        capture("player-error", app)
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
        type("sam", app)
        // The username keyboard's button says next, and opens the password keyboard.
        pressKeyboardButton()
        Thread.sleep(forTimeInterval: 2)
        type("fake", app)
        pressKeyboardButton()
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))

        remote.press(.up)
        for _ in 0..<4 { remote.press(.right) }
        XCTAssertTrue(app.descendants(matching: .any)["setting.Quality"].firstMatch.waitForExistence(timeout: 10))
        capture("settings", app)
        // Choosing something has to stick and leave focus in Settings.
        let quality = app.descendants(matching: .any)["setting.Quality"].firstMatch
        remote.press(.down)
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 1.5)
        capture("settings-quality", app)
        // Back leaves the list without leaving Settings.
        remote.press(.menu)
        XCTAssertTrue(quality.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 1.5)
        remote.press(.down)
        remote.press(.select)
        XCTAssertTrue(quality.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        capture("settings-changed", app)
        XCTAssertTrue(app.staticTexts["4K, 40 Mbps"].exists || "\(quality.label) \(quality.value ?? "")".contains("4K"))
        let signOut = app.buttons["Sign Out"]
        for _ in 0..<15 where !(signOut.exists && signOut.hasFocus) {
            remote.press(.down)
            Thread.sleep(forTimeInterval: 0.4)
        }
        capture("settings-account", app)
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

    /// Moves to a card one press at a time. Where focus starts after launch can vary.
    private func focus(_ title: String, _ app: XCUIApplication) {
        let card = app.buttons[title].firstMatch
        let focused = app.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
        for _ in 0..<15 where !card.hasFocus {
            if focused.exists {
                let (from, to) = (focused.frame, card.frame)
                if from.midY < to.minY {
                    XCUIRemote.shared.press(.down)
                } else if from.midY > to.maxY {
                    XCUIRemote.shared.press(.up)
                } else {
                    XCUIRemote.shared.press(from.midX > to.midX ? .left : .right)
                }
            }
            Thread.sleep(forTimeInterval: 0.6)
        }
        XCTAssertTrue(card.hasFocus)
    }

    private func openCodeScreen(_ app: XCUIApplication) {
        XCTAssertTrue(app.textFields["signin.address"].waitForExistence(timeout: 20))
        capture("signin-address", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        type("media.test", app)
        pressKeyboardButton()
        XCTAssertTrue(app.staticTexts["signin.code"].waitForExistence(timeout: 10))
    }

    /// A slow machine shows the keyboard before it is ready, and loses what is typed.
    private func type(_ text: String, _ app: XCUIApplication) {
        Thread.sleep(forTimeInterval: 2)
        app.typeText(text)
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
