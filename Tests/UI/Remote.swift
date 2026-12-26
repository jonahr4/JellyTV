import XCTest

/// Shared by every test that drives the app with the remote.
@MainActor
extension XCTestCase {
    /// Moves to a card one press at a time. Where focus starts after launch can vary.
    func focus(_ title: String, _ app: XCUIApplication) {
        let card = app.buttons[title].firstMatch
        let focused = app.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
        for _ in 0..<20 where !(card.exists && card.hasFocus) {
            if !card.exists {
                // Rows further down aren't there until they are close to the screen.
                XCUIRemote.shared.press(.down)
            } else if focused.exists {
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

    /// `scripts/export-screenshots.py` collects these by name.
    func capture(_ name: String, _ app: XCUIApplication) {
        // Lets focus and navigation animations finish.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
