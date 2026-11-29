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
        let shield = app.buttons["reel-protection"].firstMatch
        let active = NSPredicate(format: "value == %@", "Active")
        expectation(for: active, evaluatedWith: shield)
        waitForExpectations(timeout: 5)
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

    func testNativeSwipeOnPortalReaderReturnsToOrigin() {
        let app = openFixture()
        let surface = app.webViews.staticTexts["Glisser ici pour changer de Reel"].firstMatch
        XCTAssertTrue(surface.waitForExistence(timeout: 5))
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 75))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testActiveCardChangeWithoutURLOrVideoReplacementReturnsToOrigin() {
        let app = openFixture()
        app.webViews.buttons["Avancer sans changer URL"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

    func testTouchEndEntryWithoutClickOrURLChangeIsProtected() {
        let app = openFixture(touchEndOnly: true)
        XCTAssertEqual(app.buttons["reel-protection"].firstMatch.value as? String, "Active")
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
        XCTAssertEqual(app.buttons["reel-protection"].firstMatch.value as? String, "En attente")
    }

    func testNativeURLObservationBlocksHistoryChangeWithoutScriptNotification() {
        let app = openFixture(extraFlags: ["--hf-ignore-script-block"])
        app.webViews.buttons["Changer URL uniquement"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Page d’origine"].firstMatch.waitForExistence(timeout: 5))
    }

}
