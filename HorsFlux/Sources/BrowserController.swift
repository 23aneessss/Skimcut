import SwiftUI
import WebKit
import AVFoundation

@MainActor
final class BrowserController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView
    let platform: Platform
    private let policy: NavigationPolicy
    private let bridge = ReelMessageBridge()
    private var reelSession = SingleReelSession()
    private var originURL: URL?
    private var originItem: WKBackForwardListItem?
    private var lastAllowedURL: URL?
    private var lastReplacement: (url: URL, time: Date)?
    private var returnTask: Task<Void, Never>?
    private var backObservation: NSKeyValueObservation?
    #if DEBUG
    private var usesLocalReelFixture: Bool {
        platform == .instagram && ProcessInfo.processInfo.arguments.contains("--hf-reel-fixture")
    }
    #endif
    @Published var notice: String?
    @Published var externalURL: URL?
    @Published var canGoBack = false
    @Published var reelBlocked = false
    @Published var microphoneDenied = false

    static let routeHook = """
        (() => {
            if (window.top !== window || window.__hfRouteHook) return;
            if (location.protocol !== 'https:' || !['instagram.com','www.instagram.com','youtube.com','www.youtube.com','m.youtube.com','snapchat.com','www.snapchat.com','web.snapchat.com'].includes(location.hostname)) return;
            if (/^\\/(?:web\\/)?(?:accounts|challenge|two_factor|oauth|signin|ServiceLogin|login|signup|auth)(\\/|$)/.test(location.pathname)) return;
            window.__hfRouteHook = true;
            for (const name of ['pushState', 'replaceState']) {
                const original = history[name];
                history[name] = function(...args) {
                    const result = original.apply(this, args);
                    dispatchEvent(new Event('horsflux:route'));
                    return result;
                };
            }
        })();
        """

    static func filterSource(platform: Platform, settings: FilterSettings) throws -> String {
        guard let file = Bundle.main.url(forResource: "filters", withExtension: "js") else {
            throw CocoaError(.fileNoSuchFile)
        }
        var source = try String(contentsOf: file, encoding: .utf8)
        if platform == .instagram {
            guard let guardFile = Bundle.main.url(forResource: "reel-guard", withExtension: "js") else {
                throw CocoaError(.fileNoSuchFile)
            }
            source += "\n" + (try String(contentsOf: guardFile, encoding: .utf8))
        }
        let data = try JSONEncoder().encode(settings)
        return source.replacingOccurrences(of: "__HF_CONFIG__", with: String(decoding: data, as: UTF8.self))
            .replacingOccurrences(of: "__HF_PLATFORM__", with: platform.rawValue)
    }

    init(platform: Platform, settings: FilterSettings) {
        self.platform = platform
        policy = NavigationPolicy(platform: platform, settings: settings)
        lastAllowedURL = platform.home
        let configuration = WKWebViewConfiguration()
        #if DEBUG
        configuration.websiteDataStore = platform == .instagram && ProcessInfo.processInfo.arguments.contains("--hf-reel-fixture")
            ? .nonPersistent() : .default()
        #else
        configuration.websiteDataStore = .default()
        #endif
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        let source = try? Self.filterSource(platform: platform, settings: settings)
        if let source {
            configuration.userContentController.addUserScript(
                WKUserScript(source: Self.routeHook, injectionTime: .atDocumentStart,
                             forMainFrameOnly: true, in: .page))
            configuration.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentStart,
                             forMainFrameOnly: true, in: .defaultClient))
        }
        if platform == .instagram {
            configuration.userContentController.addScriptMessageHandler(
                bridge, contentWorld: .defaultClient, name: "horsFluxReel")
        }
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        bridge.owner = self
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        backObservation = webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] view, _ in
            Task { @MainActor [weak self] in self?.canGoBack = view.canGoBack }
        }
        #if DEBUG
        webView.isInspectable = true
        #endif
        if source == nil {
            notice = "Les règles de filtrage sont introuvables. Ferme puis relance l’application."
        } else {
            #if DEBUG
            open(usesLocalReelFixture ? URL(string: "https://www.instagram.com/explore/search/")! : platform.home)
            #else
            open(platform.home)
            #endif
        }
    }

    func open(_ url: URL) {
        clearReelSession()
        notice = nil
        externalURL = nil
        loadPage(url)
    }

    private func loadPage(_ url: URL) {
        #if DEBUG
        if usesLocalReelFixture {
            // Account-free cross-layer fixture. It cannot load private Instagram data.
            webView.loadHTMLString(Self.localReelFixtureHTML, baseURL: url)
            return
        }
        #endif
        webView.load(URLRequest(url: url))
    }

    func reload() {
        notice = nil
        externalURL = nil
        webView.reload()
    }

    private func clearReelSession() {
        returnTask?.cancel()
        returnTask = nil
        reelSession.clear()
        originURL = nil
        originItem = nil
        reelBlocked = false
    }

    private func selectReel(_ id: String, userInitiated: Bool) -> Bool {
        let isNew = reelSession.id == nil
        guard reelSession.select(id, userInitiated: userInitiated) else { return false }
        if isNew {
            originURL = lastAllowedURL ?? platform.home
            let candidates = [webView.backForwardList.currentItem].compactMap { $0 } + webView.backForwardList.backList.reversed()
            originItem = candidates.first(where: { $0.url == originURL })
        }
        return true
    }

    private func isAuthentication(_ url: URL) -> Bool {
        platform.allowsAuthentication(url.host?.lowercased() ?? "") ||
        ["accounts", "challenge", "two_factor", "oauth"].contains(url.path.split(separator: "/").first.map(String.init) ?? "")
    }

    private func observeRoute() {
        guard let url = webView.url, platform.owns(url.host?.lowercased() ?? ""),
              !isAuthentication(url), !InstagramReel.isViewer(url),
              !(reelSession.id != nil && InstagramReel.postID(in: url) != nil) else { return }
        lastAllowedURL = url
        if reelSession.entered && !reelSession.blocked { clearReelSession() }
    }

    func returnToReelOrigin() {
        let target = originURL ?? lastAllowedURL ?? platform.home
        let item = originItem
        clearReelSession()
        notice = "Un seul Reel à la fois. Tu es revenu à ta page précédente."
        externalURL = nil
        if let item, webView.backForwardList.backList.contains(where: { $0 === item }) {
            webView.go(to: item)
        } else {
            loadPage(target)
        }
    }

    private func blockReel() {
        guard !reelBlocked else { return }
        reelSession.block()
        reelBlocked = true
        webView.evaluateJavaScript("document.querySelectorAll('video').forEach(v => v.pause())",
                                   in: nil, in: .defaultClient, completionHandler: nil)
        returnTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            self?.returnToReelOrigin()
        }
    }

    fileprivate func handleReelMessage(_ message: WKScriptMessage,
                                      reply: @escaping (Any?, String?) -> Void) {
        guard platform == .instagram, message.webView === webView, message.frameInfo.isMainFrame,
              webView.url?.scheme == "https", platform.owns(webView.url?.host?.lowercased() ?? ""),
              message.frameInfo.securityOrigin.protocol == "https",
              [0, 443].contains(message.frameInfo.securityOrigin.port),
              platform.owns(message.frameInfo.securityOrigin.host.lowercased()),
              let body = message.body as? [String: Any], let kind = body["kind"] as? String else {
            reply(nil, "Origin not allowed")
            return
        }
        switch kind {
        case "ready": break
        case "select":
            guard let id = body["id"] as? String,
                  let url = URL(string: "https://www.instagram.com/reel/" + id + "/"),
                  InstagramReel.id(in: url) == id else { reply(nil, "Invalid selection"); return }
            observeRoute()
            guard selectReel(id, userInitiated: true) else { blockReel(); reply(nil, "Selection blocked"); return }
        case "enter": reelSession.enter()
        case "route": observeRoute()
        case "leave": clearReelSession(); observeRoute()
        case "block": blockReel()
        case "return": returnToReelOrigin()
        default: reply(nil, "Unknown event"); return
        }
        reply(["id": reelSession.blocked ? NSNull() : (reelSession.id as Any? ?? NSNull()),
               "blocked": reelSession.blocked], nil)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if platform == .instagram, let id = InstagramReel.id(in: url) ?? InstagramReel.postID(in: url), reelSession.id == nil {
            // Even linkActivated can come from a scripted click. A selection must originate
            // from the isolated listener's trusted event, not from navigation type alone.
            webView.evaluateJavaScript("window.__hfReelIntent", in: nil, in: .defaultClient) { [weak self] result in
                guard let self else { decisionHandler(.cancel); return }
                if case .success(let value) = result, value as? String == id {
                    self.observeRoute()
                    _ = self.selectReel(id, userInitiated: true)
                }
                self.applyPolicy(url, decisionHandler: decisionHandler)
            }
            return
        }
        applyPolicy(url, decisionHandler: decisionHandler)
    }

    private func applyPolicy(_ url: URL, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        switch policy.decide(url, selectedReelID: reelSession.blocked ? nil : reelSession.id) {
        case .allow:
            if platform == .instagram, (InstagramReel.id(in: url) ?? InstagramReel.postID(in: url)) == reelSession.id,
               reelSession.id != nil { reelSession.enter() }
            decisionHandler(.allow)
        case .replace(let target):
            decisionHandler(.cancel)
            if let previous = lastReplacement, previous.url == target,
               Date().timeIntervalSince(previous.time) < 5 {
                notice = "Le site revient au lecteur bloqué. Reviens à l’accueil."
                return
            }
            lastReplacement = (target, Date())
            loadPage(target)
        case .block(let message):
            decisionHandler(.cancel)
            if platform == .instagram && (InstagramReel.isViewer(url) || (reelSession.id != nil && InstagramReel.postID(in: url) != nil)) { blockReel() }
            else { notice = message }
        case .external(let url):
            decisionHandler(.cancel)
            externalURL = url
            notice = "Ce lien s’ouvre dans Safari, où les filtres Hors Flux ne s’appliquent pas."
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { observeRoute() }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, let url = action.request.url {
            // The navigation delegate has already approved this URL. Preserve the Reel session.
            notice = nil
            externalURL = nil
            loadPage(url)
        }
        return nil
    }

    static func permitsMicrophone(platform: Platform, origin: URL, page: URL?, isMainFrame: Bool) -> Bool {
        guard platform == .instagram, isMainFrame, origin.scheme == "https",
              origin.user == nil, origin.password == nil, origin.port == nil || origin.port == 443,
              platform.owns(origin.host?.lowercased() ?? ""), let page,
              page.scheme == "https", page.user == nil, page.password == nil,
              page.port == nil || page.port == 443, platform.owns(page.host?.lowercased() ?? ""),
              page.host?.lowercased() == origin.host?.lowercased() else { return false }
        return page.path == "/direct" || page.path.hasPrefix("/direct/")
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let originURL = URL(string: "\(origin.protocol)://\(origin.host):\(origin.port == 0 ? 443 : origin.port)")
        guard type == .microphone, let originURL,
              Self.permitsMicrophone(platform: platform, origin: originURL, page: webView.url,
                                     isMainFrame: frame.isMainFrame) else {
            decisionHandler(.deny)
            return
        }
        let authorization = AVCaptureDevice.authorizationStatus(for: .audio)
        if authorization == .denied || authorization == .restricted {
            microphoneDenied = true
            notice = "Le microphone est désactivé. Autorise-le dans les réglages pour enregistrer un vocal Instagram."
            decisionHandler(.deny)
        } else {
            microphoneDenied = false
            decisionHandler(.prompt)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { record(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { record(error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        notice = "La page s’est arrêtée. Utilise Recharger pour réessayer."
    }
    private func record(_ error: Error) {
        let failure = error as NSError
        guard !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled),
              !(failure.domain == WKError.errorDomain && failure.code == 102) else { return }
        notice = "La page n’a pas pu se charger. Vérifie ta connexion puis réessaie."
    }
}

@MainActor
private final class ReelMessageBridge: NSObject, WKScriptMessageHandlerWithReply {
    weak var owner: BrowserController?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard let owner else { replyHandler(nil, "Browser closed"); return }
        owner.handleReelMessage(message, reply: replyHandler)
    }
}

struct BrowserView: UIViewRepresentable {
    let controller: BrowserController
    func makeUIView(context: Context) -> WKWebView { controller.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

#if DEBUG
extension BrowserController {
    // Only loaded with --hf-reel-fixture, never shown in the normal application.
    static let localReelFixtureHTML = """
    <!doctype html><html lang="fr"><head><meta name="viewport" content="width=device-width,initial-scale=1.0">
    <style>
    :root {color-scheme:light dark;font:17px system-ui;background:Canvas;color:CanvasText}
    body {margin:0;padding:20px;box-sizing:border-box} a,button {font:inherit;min-height:44px;padding:12px;display:inline-block}
    article {border:1px solid GrayText;padding:16px;position:relative} video {display:block;width:100%;height:240px}
    #comments {height:100px;overflow-y:auto;border:1px solid GrayText;margin-top:16px;padding:12px}
    input {font:inherit;box-sizing:border-box;max-width:100%;padding:12px;margin:12px 0}
    </style></head><body><main id="content"></main><script>
    function draw() {
        const root = document.getElementById('content');
        if (location.pathname.startsWith('/reel/')) {
            root.innerHTML = '<h1>Reel choisi</h1><p>Fixture locale, sans compte et sans média envoyé.</p><article><video controls></video><a href="/reel/first/">Publication choisie</a><button id="next" aria-label="Reel suivant">Reel suivant</button></article><div id="comments"><div style="height:600px">Commentaires : leur défilement reste autorisé.</div></div><input placeholder="Écrire un commentaire"><p>Un geste vertical sur le lecteur doit interrompre cette vue.</p>';
            document.getElementById('next').onclick = () => history.pushState({}, '', '/reel/second/');
        } else {
            root.innerHTML = '<h1>Page d’origine</h1><p>Fixture locale : recherche, message ou Story. Aucun compte n’est connecté.</p><a id="chosen" href="/reel/first/">Ouvrir le Reel choisi</a><input placeholder="Saisir du texte pour tester le clavier">';
            document.getElementById('chosen').onclick = event => {
                event.preventDefault(); history.pushState({}, '', '/reel/first/'); draw();
                document.querySelector('video')?.dispatchEvent(new Event('play'));
            };
        }
    }
    addEventListener('popstate', draw); draw();
    </script></body></html>
    """
}
#endif
