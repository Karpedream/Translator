//
//  Updater.swift
//  translator
//

import Sparkle

/// Updates the app from GitHub Releases. Sparkle installs only updates signed with our private key.
@MainActor
final class Updater: NSObject {

    /// How long the panel must stay closed before restarting, so nobody loses text they are working on.
    private static let idleTime = Duration.seconds(600)

    private var controller: SPUStandardUpdaterController?
    private var installAndRelaunch: (() -> Void)?
    private var pendingInstall: Task<Void, Never>?

    var isPanelOpen = false {
        didSet { scheduleInstall() }
    }

    override init() {
        super.init()
        #if !DEBUG // A development build would replace itself with the latest release.
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        #endif
    }

    var canCheckForUpdates: Bool { controller?.updater.canCheckForUpdates ?? false }

    /// Checks once a day, then downloads and installs without asking. Sparkle remembers the choice.
    var updatesAutomatically: Bool {
        get { controller.map { $0.updater.automaticallyChecksForUpdates && $0.updater.automaticallyDownloadsUpdates } ?? false }
        set {
            controller?.updater.automaticallyChecksForUpdates = newValue
            controller?.updater.automaticallyDownloadsUpdates = newValue
        }
    }

    func checkForUpdates() { controller?.checkForUpdates(nil) }

    private func scheduleInstall() {
        pendingInstall?.cancel()
        guard let installAndRelaunch, !isPanelOpen else { return }
        pendingInstall = Task {
            try? await Task.sleep(for: Self.idleTime)
            if !Task.isCancelled { installAndRelaunch() }
        }
    }
}

extension Updater: SPUUpdaterDelegate {

    /// Sparkle would wait for the app to quit, which a menu bar app rarely does.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        installAndRelaunch = immediateInstallHandler
        scheduleInstall()
        return true
    }
}
