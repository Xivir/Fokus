import SwiftUI
import WebKit
import UIKit

/// Instagram/YouTube i en egen webbvy, med filter.js injicerat på varje sida.
struct WebView: UIViewRepresentable {
    let site: Site
    let filters: Filters
    @Binding var pendingURL: URL?

    // Vanlig mobil-Safari, så sajterna visar sin mobilversion och tillåter inloggning.
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    // En webbvy per sajt lever kvar hela tiden, så du hamnar där du var när du öppnar igen.
    func makeCoordinator() -> Coordinator { WebStore.coordinator(for: site) }

    func makeUIView(context: Context) -> WKWebView {
        if let existing = context.coordinator.web {
            existing.removeFromSuperview()
            return existing
        }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()              // sparar inloggningen
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = .all // ingen autoplay

        let web = WKWebView(frame: .zero, configuration: config)
        web.customUserAgent = Self.userAgent
        web.allowsBackForwardNavigationGestures = true
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.reload(_:)), for: .valueChanged)
        web.scrollView.refreshControl = refresh

        context.coordinator.web = web
        context.coordinator.install(filters)
        if pendingURL == nil { web.load(URLRequest(url: site.home)) } // annars laddar updateUIView länken
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let c = context.coordinator
        if c.filters != filters {
            c.install(filters)
            c.applyLive()
        }
        if let url = pendingURL {
            web.load(URLRequest(url: url))
            DispatchQueue.main.async { pendingURL = nil }
        }
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let site: Site
        var web: WKWebView?
        var filters: Filters?

        init(site: Site) { self.site = site }

        func install(_ f: Filters) {
            filters = f
            guard let ucc = web?.configuration.userContentController else { return }
            ucc.removeAllUserScripts()
            ucc.addUserScript(WKUserScript(source: "window.__FOKUS = \(f.json);",
                                           injectionTime: .atDocumentStart, forMainFrameOnly: true))
            ucc.addUserScript(WKUserScript(source: FilterScript.source,
                                           injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        func applyLive() {
            guard let f = filters else { return }
            web?.evaluateJavaScript("window.__FOKUS = \(f.json); window.__fokusApply && window.__fokusApply();")
        }

        @objc func reload(_ sender: UIRefreshControl) {
            web?.reload()
            sender.endRefreshing()
        }

        // Stoppar /reels/, /explore/ och /shorts/ redan innan sidan laddas,
        // och öppnar länkar till andra sajter i Safari.
        func webView(_ webView: WKWebView,
                     decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url, let host = url.host else {
                decisionHandler(.allow); return
            }
            let isMain = action.targetFrame?.isMainFrame ?? true

            if isMain, let f = filters, Blocklist.isBlocked(url, f) {
                decisionHandler(.cancel)
                webView.load(URLRequest(url: Blocklist.redirect(url) ?? site.home))
                return
            }
            if isMain, action.navigationType == .linkActivated, !Blocklist.isAllowedHost(host) {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        // target="_blank": öppna i samma vy (eller Safari om det är en annan sajt).
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                if let host = url.host, Blocklist.isAllowedHost(host) {
                    webView.load(URLRequest(url: url))
                } else {
                    UIApplication.shared.open(url)
                }
            }
            return nil
        }
    }
}

@MainActor
enum WebStore {
    private static var coordinators: [Site: WebView.Coordinator] = [:]

    static func coordinator(for site: Site) -> WebView.Coordinator {
        if let c = coordinators[site] { return c }
        let c = WebView.Coordinator(site: site)
        coordinators[site] = c
        return c
    }
}

enum Blocklist {
    static let allowedSuffixes = [
        "instagram.com", "cdninstagram.com", "facebook.com", "fbcdn.net",
        "youtube.com", "youtu.be", "ytimg.com", "ggpht.com", "googlevideo.com",
        "google.com", "gstatic.com", "googleusercontent.com",
    ]

    static func isAllowedHost(_ host: String) -> Bool {
        allowedSuffixes.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    static func isBlocked(_ url: URL, _ f: Filters) -> Bool {
        let host = url.host ?? ""
        let p = url.path
        if host.hasSuffix("instagram.com") {
            if f.igReels && (p == "/reels" || p == "/reels/") { return true } // en enskild reel är okej
            if f.igExplore && (p == "/explore" || p == "/explore/") { return true }
        }
        if host.hasSuffix("youtube.com") && f.ytShorts && p.hasPrefix("/shorts/") { return true }
        return false
    }

    static func redirect(_ url: URL) -> URL? {
        let host = url.host ?? ""
        let parts = url.path.split(separator: "/")
        if host.hasSuffix("youtube.com"), parts.count >= 2, parts[0] == "shorts" {
            return URL(string: "https://m.youtube.com/watch?v=\(parts[1])")
        }
        if host.hasSuffix("instagram.com"), parts.first == "explore" {
            return URL(string: "https://www.instagram.com/explore/search/")
        }
        return nil
    }
}
