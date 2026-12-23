//
//  StatusBarController.swift
//  translator
//

import AppKit
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

/// Choices the user makes in the options menu.
struct PanelSettings {
    private static let closesOnOutsideClickKey = "closesOnOutsideClick"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Self.closesOnOutsideClickKey: true])
    }

    var closesOnOutsideClick: Bool {
        get { defaults.bool(forKey: Self.closesOnOutsideClickKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.closesOnOutsideClickKey) }
    }
}

/// Owns the menu bar icon, the popover (left click) and the options menu (right click).
@MainActor
final class StatusBarController: NSObject {

    /// Set this once the privacy policy is hosted; the menu item then appears automatically.
    private static let privacyPolicyURL: URL? = nil

    private let browser: BrowserModel
    private let settings = PanelSettings()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let anchor = PanelAnchor()
    private let updater = Updater()
    private var clickMonitor: Any?
    private var hotKey: HotKey?

    init(browser: BrowserModel) {
        self.browser = browser
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "globe", accessibilityDescription: String(localized: "Translator"))
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // `.transient` would always close the popover on an outside click. Here the user decides,
        // and clicks in the menu bar close it either way (see startWatchingClicks).
        popover.behavior = .applicationDefined
        // While a closing animation runs the popover still counts as shown, so a quick click on the
        // icon (as Ice sends) would close it again instead of opening it.
        popover.animates = false
        popover.delegate = self
        popover.contentSize = ContentView.size
        popover.contentViewController = NSHostingController(rootView: ContentView(browser: browser))

        // ⌃⌥T from any app
        hotKey = HotKey(keyCode: kVK_ANSI_T, modifiers: controlKey | optionKey) { [weak self] in
            self?.togglePopover()
        }
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if wantsMenu {
            showMenu()
        } else {
            togglePopover()
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            anchor.show(popover, below: button)
            updater.isPanelOpen = true
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
            browser.focusInput()
            startWatchingClicks()
        }
    }

    // MARK: - Hiding on outside clicks

    /// Global monitors only see clicks sent to other apps, and need no permission for the mouse.
    private func startWatchingClicks() {
        guard clickMonitor == nil else { return }
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeIfNeeded(forClickAt: NSEvent.mouseLocation) }
        }
    }

    private func closeIfNeeded(forClickAt point: NSPoint) {
        // Menu bar managers move icons by sending clicks from outside every screen; those are not the user's.
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) else { return }
        // Our own icon already toggles the popover.
        if let ownIcon = statusItem.button?.window?.frame, NSMouseInRect(point, ownIcon, false) { return }
        // The file picker runs in another process, so choosing a file looks like an outside click.
        let isChoosingFile = NSApp.windows.contains { $0 is NSSavePanel && $0.isVisible }
        if settings.closesOnOutsideClick && !isChoosingFile {
            popover.performClose(nil)
            return
        }
        // In full screen the menu bar is not part of visibleFrame, so fall back to its thickness.
        let height = max(screen.frame.maxY - screen.visibleFrame.maxY, NSStatusBar.system.thickness)
        if Self.isInMenuBar(point, screenFrame: screen.frame, menuBarHeight: height) {
            popover.performClose(nil)
        }
    }

    static func isInMenuBar(_ point: NSPoint, screenFrame: NSRect, menuBarHeight: CGFloat) -> Bool {
        NSMouseInRect(point, screenFrame, false) && point.y > screenFrame.maxY - menuBarHeight
    }

    // MARK: - Options menu

    private func showMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let toggle = item(popover.isShown ? "Hide Translator" : "Show Translator", #selector(togglePopover))
        if hotKey != nil { // Advertise the shortcut only if it was registered
            toggle.keyEquivalent = "t"
            toggle.keyEquivalentModifierMask = [.control, .option]
        }
        menu.addItem(toggle)
        menu.addItem(.separator())
        menu.addItem(item("Go to Translate", #selector(goHome)))
        menu.addItem(item("Reload", #selector(reload)))
        menu.addItem(item("Open in Browser", #selector(openInBrowser)))
        menu.addItem(.separator())

        let autoClose = item("Close When Clicking Outside", #selector(toggleCloseOnOutsideClick))
        autoClose.state = settings.closesOnOutsideClick ? .on : .off
        menu.addItem(autoClose)
        let login = item("Launch at Login", #selector(toggleLaunchAtLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(item("Sign Out and Clear Data…", #selector(clearData)))
        menu.addItem(.separator())

        let check = item("Check for Updates…", #selector(checkForUpdates))
        check.isEnabled = updater.canCheckForUpdates
        menu.addItem(check)
        let autoUpdate = item("Update Automatically", #selector(toggleAutomaticUpdates))
        autoUpdate.state = updater.updatesAutomatically ? .on : .off
        menu.addItem(autoUpdate)
        if Self.privacyPolicyURL != nil {
            menu.addItem(item("Privacy Policy", #selector(openPrivacyPolicy)))
        }
        menu.addItem(.separator())

        let quit = NSMenuItem(title: String(localized: "Quit Translator"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)

        // Attach only while open; a permanent menu would swallow left clicks.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func item(_ title: LocalizedStringResource, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: title), action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func goHome() { browser.goHome() }
    @objc private func reload() { browser.reload() }
    @objc private func openInBrowser() { browser.openHomeInBrowser() }

    @objc private func checkForUpdates() { updater.checkForUpdates() }
    @objc private func toggleAutomaticUpdates() { updater.updatesAutomatically.toggle() }

    @objc private func openPrivacyPolicy() {
        if let url = Self.privacyPolicyURL { NSWorkspace.shared.open(url) }
    }

    @objc private func toggleCloseOnOutsideClick() { settings.closesOnOutsideClick.toggle() }

    /// Opt-in only: App Review does not allow enabling this without the user's consent.
    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func clearData() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Sign out and clear data?")
        alert.informativeText = String(localized: "This removes the cookies, cache and Google session stored by Translator on this Mac.")
        alert.addButton(withTitle: String(localized: "Clear Data"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task { await browser.clearData() }
    }
}

extension StatusBarController: NSPopoverDelegate {
    func popoverDidClose(_ notification: Notification) {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        anchor.hide()
        updater.isPanelOpen = false
    }
}
