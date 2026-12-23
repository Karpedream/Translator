//
//  translatorUITests.swift
//  translatorUITests
//
//  Created by Generickle on 8/4/24.
//

import XCTest

final class translatorUITests: XCTestCase {

    private let app = XCUIApplication()
    private var icon: XCUIElement { app.statusItems.firstMatch }
    private var panel: XCUIElement { app.popovers.firstMatch }

    override func setUpWithError() throws {
        continueAfterFailure = false
        // Ask for a spot near the right edge, away from the area menu bar managers hide.
        app.launchArguments = ["-NSStatusItem Preferred Position Item-0", "250", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
    }

    override func tearDownWithError() throws {
        app.terminate()
    }

    private func requireVisibleIcon() throws {
        try XCTSkipUnless(icon.isHittable, "The icon is hidden, probably by a menu bar manager such as Ice. Show it to run this test.")
    }

    private func pressShortcut() {
        app.typeKey("t", modifierFlags: [.control, .option])
    }

    private func assertPanelCloses(line: UInt = #line) {
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: panel)
        wait(for: [closed], timeout: 5)
    }

    /// Launch arguments override the saved setting without changing it.
    private func relaunch(closesOnOutsideClick: Bool) {
        app.terminate()
        app.launchArguments += ["-closesOnOutsideClick", closesOnOutsideClick ? "YES" : "NO"]
        app.launch()
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
    }

    /// Opens the panel, then clicks in another app's window.
    private func openPanelAndClickOutside() {
        let calculator = XCUIApplication(bundleIdentifier: "com.apple.calculator")
        if calculator.state == .notRunning {
            addTeardownBlock { @MainActor in calculator.terminate() }
        }
        calculator.activate()
        let window = calculator.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        pressShortcut()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).click()
    }

    func testLaunchesInMenuBarWithoutAWindow() {
        XCTAssertEqual(app.windows.count, 0)
        XCTAssertFalse(panel.exists)
    }

    func testIconOpensAndClosesPanel() throws {
        try requireVisibleIcon()
        icon.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(panel.webViews.firstMatch.waitForExistence(timeout: 5))
        icon.click()
        assertPanelCloses()
    }

    func testShortcutOpensAndClosesPanel() {
        pressShortcut()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(panel.webViews.firstMatch.isHittable, "The panel must be on screen even if the icon is hidden")
        pressShortcut()
        assertPanelCloses()
    }

    func testRightClickShowsOptions() throws {
        try requireVisibleIcon()
        icon.rightClick()
        for title in ["Show Translator", "Reload", "Close When Clicking Outside", "Launch at Login", "Quit Translator"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 5), title)
        }
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertFalse(panel.exists)
    }

    func testClickingOutsideClosesPanelWhenEnabled() {
        relaunch(closesOnOutsideClick: true)
        openPanelAndClickOutside()
        assertPanelCloses()
    }

    func testClickingOutsideKeepsPanelOpenWhenDisabled() {
        relaunch(closesOnOutsideClick: false)
        openPanelAndClickOutside()
        XCTAssertFalse(panel.waitForNonExistence(timeout: 2))
    }

    func testUsingAnotherMenuBarItemClosesPanel() throws {
        relaunch(closesOnOutsideClick: false)
        pressShortcut()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        let controlCenter = XCUIApplication(bundleIdentifier: "com.apple.controlcenter")
        let items = controlCenter.statusItems.allElementsBoundByIndex
        try XCTUnwrap(items.first(where: \.isHittable), "No visible Control Center icon").click()
        assertPanelCloses()
        controlCenter.typeKey(.escape, modifierFlags: [])
    }
}
