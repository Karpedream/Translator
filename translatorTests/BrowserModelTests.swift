//
//  BrowserModelTests.swift
//  translatorTests
//

import Testing
import WebKit
@testable import translator

@MainActor
struct BrowserModelTests {

    private let browser = BrowserModel()

    /// Waits up to 5 seconds, because the web view reports its state asynchronously.
    private func becomesTrue(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<50 where !condition() { try await Task.sleep(for: .milliseconds(100)) }
        return condition()
    }

    @Test func sessionPersistsAndPopupsNeedAClick() {
        let configuration = browser.webView.configuration
        #expect(configuration.websiteDataStore.isPersistent)
        #expect(!configuration.preferences.javaScriptCanOpenWindowsAutomatically)
    }

    @Test func publishesHostAndRejectedSignIn() async throws {
        // Local content served under Google's URL, so the test needs no network.
        browser.webView.loadHTMLString("<p>Rejected</p>", baseURL: URL(string: "https://accounts.google.com/v3/signin/rejected"))
        #expect(try await becomesTrue { browser.host == "accounts.google.com" && browser.signInRejected })

        browser.webView.loadHTMLString("<p>Home</p>", baseURL: NavigationPolicy.home)
        #expect(try await becomesTrue { browser.host == "translate.google.com" && !browser.signInRejected })
    }

    @Test func onlyRealFailuresShowAnError() {
        func fail(_ domain: String, _ code: Int) {
            browser.webView(browser.webView, didFailProvisionalNavigation: nil, withError: NSError(domain: domain, code: code))
        }
        fail(NSURLErrorDomain, NSURLErrorCancelled)
        fail("WebKitErrorDomain", 102) // Link handed to the browser
        #expect(browser.errorMessage == nil)

        fail(NSURLErrorDomain, NSURLErrorNotConnectedToInternet)
        #expect(browser.errorMessage != nil)

        browser.webView(browser.webView, didCommit: nil)
        #expect(browser.errorMessage == nil)
    }
}
