//
//  translatorTests.swift
//  translatorTests
//
//  Created by Generickle on 8/4/24.
//

import Carbon.HIToolbox
import SwiftUI
import Testing
@testable import translator

struct NavigationPolicyTests {

    private func decision(_ url: String) throws -> NavigationPolicy.Decision {
        NavigationPolicy.decision(for: try #require(URL(string: url)))
    }

    @Test(arguments: [
        "https://translate.google.com/?sl=es&tl=en",
        "https://accounts.google.com/v3/signin/identifier",
        "https://ACCOUNTS.google.com/",
        "https://accounts.youtube.com/accounts/SetSID",
        "https://accounts.google.com.gt/accounts/SetSID",
        "https://accounts.google.co.uk/accounts/SetSID",
        "https://accounts.google.es/accounts/SetSID",
        "https://www.google.com/accounts/Logout2",
        "about:blank",
    ])
    func translateAndSignInStayInPanel(url: String) throws {
        #expect(try decision(url) == .allow)
    }

    @Test(arguments: [
        "https://www.google.com/search?q=hola",
        "https://sites.google.com/view/phishing",
        "https://example-com.translate.goog/",
        "http://translate.google.com/",
        "https://translate.google.com:8443/",
    ])
    func otherSitesOpenInBrowser(url: String) throws {
        #expect(try decision(url) == .openExternally)
    }

    @Test(arguments: [
        "https://accounts.google.com.evil.com/",
        "https://accounts.google.evil.com/",
        "https://evil-accounts.google.com/",
        "https://accounts.google.com@evil.com/",
        "https://accountsXgoogle.com/",
    ])
    func lookalikeHostsAreNotTrusted(url: String) throws {
        #expect(try decision(url) == .openExternally)
    }

    @Test(arguments: ["file:///etc/passwd", "javascript:alert(1)", "facetime://123", "data:text/html,hi"])
    func otherSchemesAreBlocked(url: String) throws {
        #expect(try decision(url) == .block)
    }

    @Test(arguments: [
        ("https://accounts.google.com/v3/signin/rejected?rrk=46", true),
        ("https://accounts.google.com/v3/signin/identifier", false),
        ("https://evil.com/signin/rejected", false),
    ])
    func detectsRejectedSignIn(url: String, isRejected: Bool) throws {
        #expect(NavigationPolicy.isSignInRejected(try #require(URL(string: url))) == isRejected)
    }
}

@MainActor
struct MenuBarClickTests {

    @Test(arguments: [
        (NSPoint(x: -100, y: 1980), true),  // Very top edge
        (NSPoint(x: -100, y: 1960), true),
        (NSPoint(x: -100, y: 1950), false), // Just below the menu bar
        (NSPoint(x: -100, y: 1000), false),
        (NSPoint(x: 100, y: 1970), false),  // Another screen
    ])
    func detectsOnlyMenuBarClicks(point: NSPoint, isInMenuBar: Bool) {
        // A second display placed above and to the left, so its origin is not zero.
        let screen = NSRect(x: -1920, y: 900, width: 1920, height: 1080)
        #expect(StatusBarController.isInMenuBar(point, screenFrame: screen, menuBarHeight: 24) == isInMenuBar)
    }
}

@MainActor
struct PanelAnchorTests {

    private let main = NSRect(x: 0, y: 0, width: 1512, height: 982)
    private let second = NSRect(x: -1920, y: 900, width: 1920, height: 1080)

    private func anchor(iconX: CGFloat, y: CGFloat = 945, active: NSRect? = nil, lastDistance: CGFloat = 340) -> NSRect {
        PanelAnchor.frame(icon: NSRect(x: iconX, y: y, width: 34, height: 37), screens: [main, second],
                          activeScreen: active ?? main, lastDistance: lastDistance)
    }

    @Test func pointsAtAVisibleIcon() {
        #expect(anchor(iconX: 1155).origin == NSPoint(x: 1155, y: 945))
        #expect(anchor(iconX: -500, y: 1943).origin == NSPoint(x: -500, y: 1943)) // On the second display
    }

    @Test func usesTheLastPlaceWhenTheIconIsHidden() {
        #expect(anchor(iconX: -3891).midX == 1172)
        #expect(anchor(iconX: -3891, active: second).midX == -340)
        #expect(anchor(iconX: -3891, active: second).maxY == second.maxY)
    }

    @Test(arguments: [-37, 0] as [CGFloat])
    func ignoresAnIconThatIsNotInTheMenuBarYet(y: CGFloat) {
        #expect(anchor(iconX: 0, y: y).midX == 1172)
        #expect(anchor(iconX: 0, y: y).maxY == main.maxY)
    }

    @Test(arguments: [0, 9999] as [CGFloat])
    func staysOnScreen(lastDistance: CGFloat) {
        #expect(main.contains(anchor(iconX: -3891, lastDistance: lastDistance)))
    }

    /// Otherwise Ice clicks the hidden icon off screen, which opens the Apple menu.
    @Test func openingThePanelDoesNotOrderTheIconWindow() throws {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        defer { NSStatusBar.system.removeStatusItem(statusItem) }
        let button = try #require(statusItem.button)
        let popover = NSPopover()
        popover.animates = false
        popover.contentViewController = NSHostingController(rootView: Text("Test"))
        let anchor = PanelAnchor(defaults: try #require(UserDefaults(suiteName: "PanelAnchorTests")))
        anchor.show(popover, below: button)
        defer { popover.close(); anchor.hide() }
        let view = try #require(popover.contentViewController?.view)
        let state = "icon \(String(describing: button.window?.frame)), screens \(NSScreen.screens.map(\.frame))"
        #expect(popover.isShown, "\(state)")
        let panel = try #require(view.window, "\(state)")
        if let icon = button.window { #expect(panel.parent !== icon) }
        // The window also has a transparent margin for its shadow, so check what people see.
        let content = panel.convertToScreen(view.convert(view.bounds, to: nil))
        #expect(NSScreen.screens.contains { $0.frame.contains(content) },
                "content \(content), window \(panel.frame), \(state)")
    }
}

struct PanelSettingsTests {

    @Test func closingOnOutsideClickIsOnByDefaultAndRemembered() throws {
        let suite = "PanelSettingsTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(PanelSettings(defaults: defaults).closesOnOutsideClick)
        PanelSettings(defaults: defaults).closesOnOutsideClick = false
        #expect(!PanelSettings(defaults: defaults).closesOnOutsideClick)
    }
}

@MainActor
struct HotKeyTests {

    /// Delivers the same event macOS sends when the shortcut is pressed.
    private func press(id: UInt32) {
        var event: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event)
        var hotKeyID = EventHotKeyID(signature: 0x54524E53, id: id)
        SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          MemoryLayout<EventHotKeyID>.size, &hotKeyID)
        SendEventToEventTarget(event, GetApplicationEventTarget())
        ReleaseEvent(event)
    }

    @Test func onlyTheMatchingShortcutFires() throws {
        var first = 0, second = 0
        let a = try #require(HotKey(keyCode: kVK_F18, modifiers: controlKey | optionKey) { first += 1 })
        let b = try #require(HotKey(keyCode: kVK_F19, modifiers: controlKey | optionKey) { second += 1 })
        press(id: a.id)
        #expect(first == 1 && second == 0)
        press(id: b.id)
        #expect(first == 1 && second == 1)
    }
}
