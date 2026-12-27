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
        // It moved up from Recently Added to the first row.
        for _ in 0..<2 {
            remote.press(.up)
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(app.staticTexts["Next Up"].exists)
        XCTAssertLessThan(app.buttons["Copper Sky"].firstMatch.frame.midY, app.staticTexts["Next Up"].frame.minY)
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

    func testShowLeadsToSeasonsAndEpisodes() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        remote.press(.up)
        for _ in 0..<2 { remote.press(.right) }
        XCTAssertTrue(app.buttons["Saltwater County"].waitForExistence(timeout: 10))
        capture("shows", app)
        focus("The Cartographers", app)
        remote.press(.select)
        // Six episodes are watched, and the next one is started.
        let play = app.buttons["Resume S2, E1"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["1. New Ink"].waitForExistence(timeout: 10))
        capture("show-detail", app)
        remote.press(.down)
        focus("Season 1", app)
        remote.press(.select)
        XCTAssertTrue(app.buttons["1. The Blank Page"].waitForExistence(timeout: 10))
        remote.press(.down)
        capture("show-episodes", app)
        focus("2. True North", app)
        remote.press(.select)
        let episode = app.staticTexts["detail.episode"]
        XCTAssertTrue(episode.waitForExistence(timeout: 10))
        XCTAssertEqual(episode.label, "True North")
        // The show is one step back, so there's no button for it.
        XCTAssertFalse(app.buttons["Go to Show"].exists)
        capture("episode-detail", app)
        remote.press(.menu)
        XCTAssertTrue(episode.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["2. True North"].hasFocus)
    }

    func testEpisodeOnHomeLeadsToItsShow() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Next Up"].waitForExistence(timeout: 20))
        focus("Small Hours", app)
        capture("home-next-up", app)
        XCUIRemote.shared.press(.select)
        let show = app.buttons["Go to Show"]
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["detail.episode"].label, "The Night Bus")
        Thread.sleep(forTimeInterval: 1)
        // Past the version, audio, and subtitle menus, which don't report focus to tests.
        for _ in 0..<4 {
            XCUIRemote.shared.press(.right)
            Thread.sleep(forTimeInterval: 0.6)
        }
        capture("episode-from-home", app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["Play S1, E2"].waitForExistence(timeout: 10))
    }

    func testNextEpisodeIsOfferedNearTheEnd() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Next Up"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        focus("Small Hours", app)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["detail.episode"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        remote.press(.select)
        // The fake episode lasts a minute, and the button comes up halfway.
        Thread.sleep(forTimeInterval: 38)
        capture("next-episode", app)
        remote.press(.select)
        Thread.sleep(forTimeInterval: 4)
        XCTAssertFalse(app.staticTexts["Can't Play This Episode"].exists)
        let episode = app.staticTexts["detail.episode"]
        for _ in 0..<3 where !(episode.exists && episode.isHittable) {
            remote.press(.menu)
            Thread.sleep(forTimeInterval: 2)
        }
        capture("next-episode-closed", app)
        // Back past the episode, Home has moved on too.
        remote.press(.menu)
        Thread.sleep(forTimeInterval: 2)
        capture("next-episode-home", app)
    }

    func testDemoOpensWithoutAServer() {
        let app = launch("signin-waiting", reset: true)
        let demo = app.buttons["Try the Demo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 1)
        // Continue is off without an address, so the demo is next.
        XCUIRemote.shared.press(.down)
        Thread.sleep(forTimeInterval: 1)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        capture("demo", app)
    }

    func testPrivacyPolicyIsInSettings() {
        let app = launch("library")
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 20))
        let remote = XCUIRemote.shared
        remote.press(.up)
        for _ in 0..<5 { remote.press(.right) }
        goToLastSetting()
        remote.press(.up)
        Thread.sleep(forTimeInterval: 0.6)
        capture("settings-about", app)
        remote.press(.select)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'does not collect any data'")).firstMatch.waitForExistence(timeout: 10))
        capture("privacy-policy", app)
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
        XCTAssertTrue(app.staticTexts["Nothing Here Yet"].waitForExistence(timeout: 20))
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
        for _ in 0..<5 { remote.press(.right) }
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
        goToLastSetting()
        // Past the privacy policy.
        for _ in 0..<2 {
            remote.press(.up)
            Thread.sleep(forTimeInterval: 0.6)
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

    /// Settings rows don't report focus to tests, so this presses past the end and counts back from there.
    private func goToLastSetting() {
        for _ in 0..<18 {
            XCUIRemote.shared.press(.down)
            Thread.sleep(forTimeInterval: 0.4)
        }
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
}
