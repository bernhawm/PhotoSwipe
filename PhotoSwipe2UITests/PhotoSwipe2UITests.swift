//
//  PhotoSwipe2UITests.swift
//  PhotoSwipe2UITests
//
//  Launched with -uiTesting: clean settings, no photo library access (so the
//  permission prompt never blocks the run).
//

import XCTest

final class PhotoSwipe2UITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    @MainActor
    func testHomeShowsTitleAndAccessPrompt() throws {
        XCTAssertTrue(app.staticTexts["appTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["allowAccessButton"].exists)
        XCTAssertTrue(app.buttons["settingsButton"].exists)
    }

    @MainActor
    func testSettingsCanBeOpenedAndChanged() throws {
        app.buttons["settingsButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))

        let swap = app.switches["swapToggle"]
        XCTAssertTrue(swap.waitForExistence(timeout: 2))
        XCTAssertEqual(swap.value as? String, "0")
        swap.switches.firstMatch.tap()
        XCTAssertEqual(swap.value as? String, "1")

        let haptics = app.switches["hapticsToggle"]
        XCTAssertEqual(haptics.value as? String, "1")
    }

    @MainActor
    func testPrivacyPolicyIsReachable() throws {
        app.buttons["settingsButton"].tap()
        let link = app.buttons["Privacy Policy"]
        scrollIntoView(link)
        link.tap()
        XCTAssertTrue(app.staticTexts["The short version"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testResetAsksForConfirmation() throws {
        app.buttons["settingsButton"].tap()
        let reset = app.buttons["resetCleanButton"]
        scrollIntoView(reset)
        reset.tap()
        XCTAssertTrue(app.buttons["Forget"].waitForExistence(timeout: 3))
    }

    /// Scrolls until the element is comfortably on screen, away from the home indicator.
    @MainActor
    private func scrollIntoView(_ element: XCUIElement) {
        // Lists create rows lazily, so the element may not exist until it's scrolled near.
        let limit = app.frame.maxY - 120
        for _ in 0..<8 where !element.exists || !element.isHittable || element.frame.maxY > limit {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
