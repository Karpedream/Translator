//
//  BrowserModel.swift
//  translator
//

import AppKit
import Observation
import WebKit

/// Owns the single web view for the app's lifetime and publishes the state the view needs.
@MainActor
@Observable
final class BrowserModel: NSObject {

    private(set) var host = ""
    private(set) var signInRejected = false
    private(set) var errorMessage: String?

    let webView: WKWebView
    @ObservationIgnored private var urlObservation: NSKeyValueObservation?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default() // Persistent, so the Google session survives relaunch
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self
        webView.uiDelegate = self

        // WebKit changes its properties on the main thread.
        urlObservation = webView.observe(\.url) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.urlChanged() }
        }

        goHome()
    }

    private func urlChanged() {
        host = webView.url?.host() ?? ""
        signInRejected = webView.url.map(NavigationPolicy.isSignInRejected) ?? false
    }

    func goHome() { webView.load(URLRequest(url: NavigationPolicy.home)) }

    func reload() {
        // After a failed first load there is no page to reload.
        if webView.url == nil { goHome() } else { webView.reload() }
    }

    /// Puts the cursor in the text box so typing can start right away.
    func focusInput() {
        webView.window?.makeFirstResponder(webView)
        guard webView.url?.host() == NavigationPolicy.home.host() else { return }
        webView.evaluateJavaScript("document.querySelector('textarea')?.focus()", completionHandler: nil)
    }

    func openHomeInBrowser() { NSWorkspace.shared.open(NavigationPolicy.home) }

    func clearData() async {
        let store = webView.configuration.websiteDataStore
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        goHome()
    }
}

// MARK: - WKNavigationDelegate

extension BrowserModel: WKNavigationDelegate {

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        // New windows (no target frame) are handled in createWebViewWith; iframes belong to a trusted page.
        guard navigationAction.targetFrame?.isMainFrame == true, let url = navigationAction.request.url else {
            return .allow
        }
        switch NavigationPolicy.decision(for: url) {
        case .allow:
            return .allow
        case .openExternally:
            NSWorkspace.shared.open(url)
            return .cancel
        case .block:
            return .cancel
        }
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let error = error as NSError
        // Cancelled loads and links handed to the browser are not failures.
        let isCancelled = error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
        let isPolicyChange = error.domain == "WebKitErrorDomain" && error.code == 102
        if !isCancelled && !isPolicyChange { errorMessage = error.localizedDescription }
    }

    /// macOS can kill the page process under memory pressure, which would leave a blank panel.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        reload()
    }
}

// MARK: - WKUIDelegate

extension BrowserModel: WKUIDelegate {

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        switch NavigationPolicy.decision(for: url) {
        case .allow: webView.load(navigationAction.request)
        case .openExternally: NSWorkspace.shared.open(url)
        case .block: break
        }
        return nil
    }

    /// Needed for the Images and Documents tabs to choose a file.
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        NSApp.activate(ignoringOtherApps: true)
        return await panel.begin() == .OK ? panel.urls : nil
    }
}
