//
//  ContentView.swift
//  translator
//
//  Created by Generickle on 8/4/24.
//

import SwiftUI
import WebKit

struct ContentView: View {

    /// Width of a current iPhone, so Google serves its mobile layout.
    static let size = NSSize(width: 390, height: 600)

    @ObservedObject var browser: BrowserModel

    var body: some View {
        VStack(spacing: 0) {
            addressBar
            Divider()
            if browser.signInRejected {
                notice("Google does not allow sign-in from this app.", button: "Open in Browser", action: browser.openHomeInBrowser)
            }
            if let message = browser.errorMessage {
                notice(message, button: "Try Again", action: browser.reload)
            }
            WebView(webView: browser.webView)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    /// The full host is what tells people whose page they are typing a password into.
    private var addressBar: some View {
        Label(browser.host, systemImage: "lock.fill")
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.head)
            .opacity(browser.host.isEmpty ? 0 : 1)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 28)
    }

    private func notice(_ text: String, button: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(text).font(.callout)
            Spacer()
            Button(button, action: action)
        }
        .padding(8)
        .background(.yellow.opacity(0.2))
    }
}

private struct WebView: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

#Preview {
    ContentView(browser: BrowserModel())
}
