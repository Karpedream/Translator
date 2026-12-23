//
//  NavigationPolicy.swift
//  translator
//

import Foundation

/// Decides which pages may load inside the panel. People type their Google password here, so only
/// the exact hosts needed for Translate and sign-in are allowed; other links go to the browser.
enum NavigationPolicy {

    enum Decision: Equatable {
        case allow
        case openExternally
        case block
    }

    static let home = URL(string: "https://translate.google.com")!

    // No `*.google.com` wildcard: hosts such as sites.google.com serve user-made pages.
    private static let allowedHosts: Set<String> = [
        "translate.google.com",
        "accounts.google.com",
        "accounts.youtube.com",   // Session step of the Google sign-in redirect chain
        "myaccount.google.com",
        "gds.google.com",         // Recovery-info prompts shown after sign-in
        "consent.google.com",
    ]

    // www.google.com is allowed only for sign-out and CAPTCHA pages, not for search.
    private static let allowedGooglePaths = ["/accounts/", "/sorry/"]

    static func decision(for url: URL) -> Decision {
        switch url.scheme?.lowercased() {
        case "https":
            return isTrusted(url) ? .allow : .openExternally
        case "http":
            return .openExternally
        case "about":
            return .allow
        default:
            return .block // file:, javascript:, custom app schemes…
        }
    }

    /// Google refuses sign-in from some embedded browsers and lands on this page.
    static func isSignInRejected(_ url: URL) -> Bool {
        url.host()?.lowercased() == "accounts.google.com" && url.path().contains("/signin/rejected")
    }

    private static func isTrusted(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased(), url.port == nil || url.port == 443 else { return false }
        if allowedHosts.contains(host) { return true }
        if host == "www.google.com" {
            return allowedGooglePaths.contains { url.path().hasPrefix($0) }
        }
        return isRegionalGoogleHost(host)
    }

    /// Sign-in also sets the session on the local domain, e.g. accounts.google.es, .com.gt, .co.uk.
    private static func isRegionalGoogleHost(_ host: String) -> Bool {
        host.wholeMatch(of: /(accounts|translate|consent)\.google\.(com?\.)?[a-z]{2}/) != nil
    }
}
