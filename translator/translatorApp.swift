//
//  translatorApp.swift
//  translator
//
//  Created by Generickle on 8/4/24.
//

import SwiftUI

@main
struct translatorApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    // The UI lives in the menu bar. An empty Settings scene never opens a window at launch,
    // while still giving the app the standard Edit menu (needed for ⌘C / ⌘V / ⌘A).
    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) {}
            }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusBar: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusBar = StatusBarController(browser: BrowserModel())
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
