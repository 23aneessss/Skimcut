import SwiftUI
import WebKit

@MainActor
final class BrowserController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView
    let platform: Platform
    private let policy: NavigationPolicy
    private var lastReplacement: (url: URL, time: Date)?
    @Published var notice: String?
    @Published var externalURL: URL?

    static func filterSource(platform: Platform, settings: FilterSettings) throws -> String {
        guard let file = Bundle.main.url(forResource: "filters", withExtension: "js") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let source = try String(contentsOf: file, encoding: .utf8)
        let data = try JSONEncoder().encode(settings)
        let config = String(decoding: data, as: UTF8.self)
        return source.replacingOccurrences(of: "__HF_CONFIG__", with: config)
            .replacingOccurrences(of: "__HF_PLATFORM__", with: platform.rawValue)
    }

    init(platform: Platform, settings: FilterSettings) {
        self.platform = platform
        policy = NavigationPolicy(platform: platform, settings: settings)
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        let source = try? Self.filterSource(platform: platform, settings: settings)
        if let source {
            configuration.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentStart,
                             forMainFrameOnly: true, in: .page)
            )
        }
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        #if DEBUG
        webView.isInspectable = true
        #endif
        if source == nil {
            notice = "Les règles de filtrage sont introuvables. Ferme puis relance l’application."
        } else {
            open(platform.home)
        }
    }

    func open(_ url: URL) {
        notice = nil
        externalURL = nil
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Player resources and embedded frames retain their normal navigation.
        if navigationAction.targetFrame?.isMainFrame == false {
            decisionHandler(.allow)
            return
        }
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        switch policy.decide(url) {
        case .allow:
            decisionHandler(.allow)
        case .replace(let target):
            decisionHandler(.cancel)
            if let previous = lastReplacement, previous.url == target,
               Date().timeIntervalSince(previous.time) < 5 {
                notice = "Le site revient au lecteur bloqué. Reviens à l’accueil."
                return
            }
            lastReplacement = (target, Date())
            webView.load(URLRequest(url: target))
        case .block(let message):
            decisionHandler(.cancel)
            notice = message
        case .external(let url):
            decisionHandler(.cancel)
            externalURL = url
            notice = "Ce lien s’ouvre dans Safari, où les filtres Hors Flux ne s’appliquent pas."
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            open(url)
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        record(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        record(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        notice = "La page s’est arrêtée. Utilise Recharger pour réessayer."
    }

    private func record(_ error: Error) {
        let failure = error as NSError
        guard failure.code != NSURLErrorCancelled,
              !(failure.domain == WKError.errorDomain && failure.code == 102) else { return }
        notice = "La page n’a pas pu se charger. Vérifie ta connexion puis réessaie."
    }
}

struct BrowserView: UIViewRepresentable {
    let controller: BrowserController
    func makeUIView(context: Context) -> WKWebView { controller.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
