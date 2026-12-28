import XCTest

final class ReelSwipeTests: XCTestCase {
    private func openFixture(touchEndOnly: Bool = false, extraFlags: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--hf-reel-fixture"] + (touchEndOnly ? ["--hf-touchend-entry"] : []) + extraFlags
        app.launch()
        let chosen = app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Ouvrir le Reel choisi")).firstMatch
        XCTAssertTrue(chosen.waitForExistence(timeout: 10))
        chosen.tap()
        XCTAssertTrue(app.webViews.staticTexts["Reel choisi"].firstMatch.waitForExistence(timeout: 5))
        return app
    }


    func testReaderWithoutPermalinkOrRouteActivatesAndBlocksAdvance() {
        let app = openFixture(extraFlags: ["--hf-opaque-reader"])
        XCTAssertTrue(app.buttons["browser-back"].firstMatch.waitForExistence(timeout: 5))
        app.webViews.buttons["Avancer sans changer URL"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testReaderWithoutPermalinkNativeSwipeIsProtected() {
        let app = openFixture(extraFlags: ["--hf-opaque-reader", "--hf-ignore-script-block"])
        let surface = app.webViews.staticTexts["Glisser ici pour changer de Reel"].firstMatch
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testCompactBackReturnsToAnUnobstructedHome() {
        let app = openFixture()
        let back = app.buttons["browser-back"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(back.exists)
        XCTAssertFalse(app.buttons["Réseaux"].exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Tu es revenu")).firstMatch.exists)
    }

    func testEdgeSwipeFromNetworkHomeReturnsToLauncher() {
        let app = XCUIApplication()
        app.launchArguments = ["--hf-reel-fixture", "--hf-start-on-launcher"]
        app.launch()
        let instagram = app.buttons["Instagram"].firstMatch
        XCTAssertTrue(instagram.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["YouTube"].firstMatch.isHittable)
        XCTAssertFalse(app.staticTexts["Navigation choisie"].exists)
        instagram.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["browser-back"].firstMatch.exists)

        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.035, dy: 0.45))
        edge.press(forDuration: 0.08, thenDragTo: edge.withOffset(CGVector(dx: 190, dy: 0)))
        XCTAssertTrue(instagram.waitForExistence(timeout: 5))
    }

    func testNativeSwipeOnPortalReaderReturnsToOrigin() {
        let app = openFixture()
        let surface = app.webViews.staticTexts["Glisser ici pour changer de Reel"].firstMatch
        XCTAssertTrue(surface.waitForExistence(timeout: 5))
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 75))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testActiveCardChangeShowsNoReturnButtonAndAutomaticallyReturns() {
        let app = openFixture()
        app.webViews.buttons["Avancer sans changer URL"].firstMatch.tap()
        let message = app.staticTexts["Un seul Reel à la fois"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 1))
        XCTAssertFalse(app.buttons["Revenir"].exists)
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(message.exists)
    }

    func testTouchEndEntryWithoutClickOrURLChangeIsProtected() {
        let app = openFixture(touchEndOnly: true)
        XCTAssertTrue(app.buttons["browser-back"].firstMatch.waitForExistence(timeout: 5))
        let surface = app.webViews.staticTexts["Glisser ici pour changer de Reel"].firstMatch
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 75))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testCommentsNativeSwipeDoesNotLeaveSelectedReel() {
        let app = openFixture()
        let heading = app.webViews.staticTexts["Commentaires"].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        let start = heading.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: 35))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -75)))
        XCTAssertTrue(app.webViews.staticTexts["Reel choisi"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Un seul Reel à la fois"].exists)
    }
    func testNativePanWorksWhenScriptBlockNotificationsAreIgnored() {
        let app = openFixture(extraFlags: ["--hf-ignore-script-block"])
        let surface = app.webViews.staticTexts["Glisser ici pour changer de Reel"].firstMatch
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 75))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testLikingAFeedCardDoesNotArmTheReelGuard() {
        let app = XCUIApplication()
        app.launchArguments = ["--hf-reel-fixture"]
        app.launch()
        let like = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", "J’aime")).firstMatch
        XCTAssertTrue(like.waitForExistence(timeout: 10))
        like.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.exists)
        XCTAssertFalse(app.buttons["browser-back"].firstMatch.exists)
    }

    func testNativeURLObservationBlocksHistoryChangeWithoutScriptNotification() {
        let app = openFixture(extraFlags: ["--hf-ignore-script-block"])
        app.webViews.buttons["Changer URL uniquement"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

}
