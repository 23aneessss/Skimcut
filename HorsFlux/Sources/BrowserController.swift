import SwiftUI
import WebKit
import AVFoundation

struct BrowserNotice {
    enum Action { case retry, settings, safari(URL) }
    let message: String
    var action: Action? = nil
}

@MainActor
final class BrowserController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {
    let webView: WKWebView
    let platform: Platform
    private let policy: NavigationPolicy
    private let bridge = ReelMessageBridge()
    private let panGuard = ReelPanGuard()
    private var reelSession = SingleReelSession()
    private var opaqueReel = false
    private var originURL: URL?
    private var originItem: WKBackForwardListItem?
    private var lastAllowedURL: URL?
    private var lastReplacement: (url: URL, time: Date)?
    private var returnTask: Task<Void, Never>?
    private var reelReturnNavigation: WKNavigation?
    private var backObservation: NSKeyValueObservation?
    private var urlObservation: NSKeyValueObservation?
    private var pendingOrigin: (url: URL, item: WKBackForwardListItem?, time: Date, candidate: String?)?
    private var panGeneration = 0
    private var panExempt: Bool?
    private var panExceeded = false
    var onExit: (() -> Void)?
    private lazy var exitGesture: UIPanGestureRecognizer = {
        let gesture = UIPanGestureRecognizer(target: self, action: #selector(handleExitGesture))
        gesture.delegate = self
        gesture.maximumNumberOfTouches = 1
        gesture.cancelsTouchesInView = false
        return gesture
    }()
    #if DEBUG
    private var usesLocalReelFixture: Bool {
        platform == .instagram && ProcessInfo.processInfo.arguments.contains("--hf-reel-fixture")
    }
    #endif
    @Published var notice: BrowserNotice?
    @Published private(set) var showsBackButton = false
    @Published var reelBlocked = false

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
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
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
        panGuard.owner = self
        if platform == .instagram { webView.addGestureRecognizer(panGuard.recognizer) }
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.addGestureRecognizer(exitGesture)
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        backObservation = webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.updateBackControls() }
        }
        urlObservation = webView.observe(\.url, options: [.old, .new]) { [weak self] _, change in
            let before = change.oldValue ?? nil, after = change.newValue ?? nil
            Task { @MainActor [weak self] in
                self?.observeNativeURL(before: before, after: after)
                self?.updateBackControls()
            }
        }
        #if DEBUG
        webView.isInspectable = true
        #endif
        if source == nil {
            notice = BrowserNotice(message: "Les règles de filtrage sont introuvables. Ferme puis relance l’application.")
        } else {
            open(platform.home)
        }
    }

    func open(_ url: URL) {
        clearReelSession()
        notice = nil
        loadPage(url)
    }

    @discardableResult
    private func loadPage(_ url: URL) -> WKNavigation? {
        #if DEBUG
        if usesLocalReelFixture {
            // Account-free cross-layer fixture. It cannot load private Instagram data.
            return webView.loadHTMLString(Self.localReelFixtureHTML, baseURL: url)
        }
        #endif
        return webView.load(URLRequest(url: url))
    }

    func reload() {
        if webView.url == originURL { clearReelSession() }
        notice = nil
        webView.reload()
    }

    private var atNetworkHome: Bool {
        guard let url = webView.url else { return true }
        return platform.owns(url.host?.lowercased() ?? "") && url.path == platform.home.path
    }

    private func updateBackControls() {
        let inReel = reelSession.id != nil
        let path = webView.url?.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        // Instagram's main tabs already provide navigation. Keep their
        // search field and inbox header clear of the floating control.
        let instagramTab = platform == .instagram && ["explore", "explore/search", "direct/inbox"].contains(path ?? "")
        showsBackButton = inReel || (!atNetworkHome && !instagramTab)
        let allowsWebBack = !inReel && !atNetworkHome && webView.canGoBack
        webView.allowsBackForwardNavigationGestures = allowsWebBack
        exitGesture.isEnabled = !inReel && atNetworkHome
    }

    func goBack() {
        guard !reelBlocked else { return }
        if reelSession.id != nil {
            returnToReelOrigin()
        } else if !atNetworkHome && webView.canGoBack {
            webView.goBack()
        } else {
            onExit?()
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.location(in: webView).x <= 24
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

    @objc private func handleExitGesture(_ gesture: UIPanGestureRecognizer) {
        let movement = gesture.translation(in: webView)
        if gesture.state == .ended && movement.x >= 54 && movement.x > abs(movement.y) * 1.4 {
            goBack()
        }
    }

    private func clearReelSession(keepingBlockVisible: Bool = false) {
        returnTask?.cancel()
        returnTask = nil
        reelReturnNavigation = nil
        reelSession.clear()
        opaqueReel = false
        pendingOrigin = nil
        panGeneration += 1
        originURL = nil
        originItem = nil
        if !keepingBlockVisible {
            reelBlocked = false
            webView.setAllMediaPlaybackSuspended(false, completionHandler: nil)
        }
        updateBackControls()
    }

    private func selectReel(_ id: String, userInitiated: Bool) -> Bool {
        let isNew = reelSession.id == nil
        guard reelSession.select(id, userInitiated: userInitiated) else { return false }
        if isNew {
            if let intent = pendingOrigin, Date().timeIntervalSince(intent.time) < 10 {
                originURL = intent.url
                originItem = intent.item
            } else {
                originURL = lastAllowedURL ?? platform.home
                let candidates = [webView.backForwardList.currentItem].compactMap { $0 } + webView.backForwardList.backList.reversed()
                originItem = candidates.first(where: { $0.url == originURL })
            }
            pendingOrigin = nil
        }
        updateBackControls()
        return true
    }

    private func isAuthentication(_ url: URL) -> Bool {
        platform.allowsAuthentication(url.host?.lowercased() ?? "") ||
        ["accounts", "challenge", "two_factor", "oauth"].contains(url.path.split(separator: "/").first.map(String.init) ?? "")
    }

    private func observeRoute() {
        guard reelSession.id == nil, let url = webView.url,
              platform.owns(url.host?.lowercased() ?? ""),
              !isAuthentication(url), !InstagramReel.isViewer(url) else { return }
        lastAllowedURL = url
    }

    private func captureReelIntent(candidate: String?) {
        guard reelSession.id == nil else { return }
        let current = webView.url
        let source = current.flatMap { url -> URL? in
            guard url.scheme == "https", platform.owns(url.host?.lowercased() ?? ""),
                  !isAuthentication(url), !InstagramReel.isViewer(url) else { return nil }
            return url
        } ?? lastAllowedURL ?? platform.home
        let items = [webView.backForwardList.currentItem].compactMap { $0 } + webView.backForwardList.backList.reversed()
        pendingOrigin = (source, items.first(where: { $0.url == source }), Date(), candidate)
    }

    private func observeNativeURL(before: URL?, after: URL?) {
        guard platform == .instagram, before != after, let after,
              after.scheme == "https", platform.owns(after.host?.lowercased() ?? "") else { return }
        guard let selected = reelSession.id else { observeRoute(); return }
        if let current = InstagramReel.id(in: after) ?? InstagramReel.postID(in: after) {
            if current != selected { blockReel() }
            else { reelSession.enter() }
        } else if after == originURL, let before,
                  InstagramReel.id(in: before) != nil || InstagramReel.postID(in: before) != nil {
            if !reelBlocked { clearReelSession() }
            observeRoute()
        }
    }

    fileprivate var canWatchReelPan: Bool {
        platform == .instagram && reelSession.id != nil && !reelBlocked
    }

    fileprivate func prepareNativePan(at point: CGPoint) {
        panGeneration += 1
        let generation = panGeneration
        panExempt = nil
        panExceeded = false
        guard webView.bounds.width > 0, webView.bounds.height > 0 else { return }
        let x = Double(point.x / webView.bounds.width), y = Double(point.y / webView.bounds.height)
        let script = "window.__hfReelGestureContext?.(\(x) * innerWidth, \(y) * innerHeight)"
        webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { [weak self] result in
            guard let self, self.panGeneration == generation else { return }
            if case .success(let value) = result, let scope = value as? [String: Any] {
                self.panExempt = scope["exempt"] as? Bool ?? false
            } else { self.panExempt = false }
            self.enforceNativePan()
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let self, self.panGeneration == generation, self.panExempt == nil else { return }
            self.panExempt = false
            self.enforceNativePan()
        }
    }

    fileprivate func observeNativePan(_ recognizer: UIPanGestureRecognizer) {
        guard canWatchReelPan else { return }
        let movement = recognizer.translation(in: webView)
        if abs(movement.y) >= 52 && abs(movement.y) > abs(movement.x) * 1.3 {
            panExceeded = true
            enforceNativePan()
        }
    }

    private func enforceNativePan() {
        if canWatchReelPan && panExceeded && panExempt == false { blockReel() }
    }

    private func returnToReelOrigin() {
        let target = originURL ?? lastAllowedURL ?? platform.home
        let item = originItem
        let automaticReturn = reelBlocked
        clearReelSession(keepingBlockVisible: automaticReturn)
        let navigation: WKNavigation?
        if let item, webView.backForwardList.backList.contains(where: { $0 === item }) {
            navigation = webView.go(to: item)
        } else {
            navigation = loadPage(target)
        }
        if automaticReturn {
            reelReturnNavigation = navigation
            if navigation == nil { clearReelSession() }
        }
    }

    private func finishReelReturn(_ navigation: WKNavigation?) {
        if let reelReturnNavigation, navigation === reelReturnNavigation { clearReelSession() }
    }

    private func blockReel() {
        guard !reelBlocked else { return }
        reelSession.block()
        reelBlocked = true
        webView.endEditing(true)
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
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
        case "intent":
            let candidate = body["id"] as? String
            if candidate == nil || candidate.flatMap({ URL(string: "https://www.instagram.com/reel/" + $0 + "/") }).flatMap({ InstagramReel.id(in: $0) }) == candidate {
                captureReelIntent(candidate: candidate)
            }
        case "select":
            guard let id = body["id"] as? String,
                  let url = URL(string: "https://www.instagram.com/reel/" + id + "/"),
                  InstagramReel.id(in: url) == id else { reply(nil, "Invalid selection"); return }
            let opaque = body["opaque"] as? Bool == true
            if opaque {
                guard let intent = pendingOrigin, Date().timeIntervalSince(intent.time) < 10 else {
                    blockReel(); reply(nil, "Missing media intent"); return
                }
            }
            observeRoute()
            opaqueReel = opaque
            guard selectReel(id, userInitiated: true) else { blockReel(); reply(nil, "Selection blocked"); return }
        case "enter": reelSession.enter()
        case "route":
            if body["viewer"] as? Bool == true { reelSession.enter() }
            else if !reelBlocked, let url = webView.url, !InstagramReel.isViewer(url) {
                clearReelSession(); observeRoute()
            }
        case "leave":
            if !reelBlocked { clearReelSession(); observeRoute() }
        case "block":
            #if DEBUG
            if !(usesLocalReelFixture && ProcessInfo.processInfo.arguments.contains("--hf-ignore-script-block")) { blockReel() }
            #else
            blockReel()
            #endif
        default: reply(nil, "Unknown event"); return
        }
        let intent = pendingOrigin.flatMap { Date().timeIntervalSince($0.time) < 10 ? $0 : nil }
        reply(["id": reelSession.blocked ? NSNull() : (reelSession.id as Any? ?? NSNull()),
               "blocked": reelSession.blocked, "opaque": opaqueReel, "origin": (originURL ?? intent?.url)?.absoluteString as Any? ?? NSNull(),
               "intent": intent != nil, "candidate": intent?.candidate as Any? ?? NSNull()], nil)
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
                notice = BrowserNotice(message: "Le site revient au lecteur bloqué. Reviens à l’accueil.")
                return
            }
            lastReplacement = (target, Date())
            loadPage(target)
        case .block(let message):
            decisionHandler(.cancel)
            if platform == .instagram && (InstagramReel.isViewer(url) || (reelSession.id != nil && InstagramReel.postID(in: url) != nil)) { blockReel() }
            else { notice = BrowserNotice(message: message) }
        case .external(let url):
            decisionHandler(.cancel)
            notice = BrowserNotice(message: "Ce lien s’ouvre dans Safari.", action: .safari(url))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishReelReturn(navigation)
        observeRoute()
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, let url = action.request.url {
            // The navigation delegate has already approved this URL. Preserve the Reel session.
            notice = nil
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
            notice = BrowserNotice(
                message: "Autorise le microphone dans les réglages pour enregistrer un vocal Instagram.",
                action: .settings
            )
            decisionHandler(.deny)
        } else {
            decisionHandler(.prompt)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finishReelReturn(navigation)
        record(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finishReelReturn(navigation)
        record(error)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        clearReelSession()
        notice = BrowserNotice(message: "La page s’est arrêtée.", action: .retry)
    }
    private func record(_ error: Error) {
        let failure = error as NSError
        guard !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled),
              !(failure.domain == WKError.errorDomain && failure.code == 102) else { return }
        notice = BrowserNotice(message: "La page n’a pas pu se charger. Vérifie ta connexion.", action: .retry)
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

@MainActor
private final class ReelPanGuard: NSObject, UIGestureRecognizerDelegate {
    weak var owner: BrowserController?
    lazy var recognizer: UIPanGestureRecognizer = {
        let recognizer = UIPanGestureRecognizer(target: self, action: #selector(moved(_:)))
        recognizer.delegate = self
        recognizer.minimumNumberOfTouches = 1
        recognizer.maximumNumberOfTouches = 1
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        return recognizer
    }()
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let owner, owner.canWatchReelPan else { return false }
        owner.prepareNativePan(at: touch.location(in: owner.webView))
        return true
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
    @objc private func moved(_ gesture: UIPanGestureRecognizer) { owner?.observeNativePan(gesture) }
}

struct BrowserView: UIViewRepresentable {
    let controller: BrowserController
    func makeUIView(context: Context) -> WKWebView { controller.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

#if DEBUG
extension BrowserController {
    // Only loaded with --hf-reel-fixture, never shown in the normal application.
    static var localReelFixtureHTML: String {
        let touchOnly = ProcessInfo.processInfo.arguments.contains("--hf-touchend-entry")
        let opaque = ProcessInfo.processInfo.arguments.contains("--hf-opaque-reader")
        return """
    <!doctype html><html lang="fr"><head><meta name="viewport" content="width=device-width,initial-scale=1.0">
    <style>
    :root{color-scheme:light dark;font:17px system-ui;background:Canvas;color:CanvasText}
    body{margin:0;padding:16px;box-sizing:border-box} a,button{font:inherit;min-height:44px;padding:12px;display:inline-block}
    h1{font-size:24px;margin:12px 0} #portal{position:absolute;top:100px;left:16px;width:calc(100% - 32px);height:320px;pointer-events:none}
    #reader{position:relative;background:Canvas;height:320px;border:1px solid GrayText}
    #track{height:100%;overflow-y:scroll;scroll-snap-type:y mandatory}
    .clip{box-sizing:border-box;min-height:100%;height:100%;scroll-snap-align:start;display:flex;flex-direction:column;align-items:center;justify-content:center;border-bottom:1px solid GrayText}
    #comments{height:90px;overflow-y:auto;border:1px solid GrayText;margin-top:12px;padding:8px}
    input{font:inherit;max-width:100%;padding:12px;box-sizing:border-box}
    </style></head><body><main id="content"></main><script>
    const touchOnly = __TOUCH_ONLY__;
    const opaque = __OPAQUE__;
    function reader() {
        if (!touchOnly && !opaque) history.pushState({}, '', '/reel/first/');
        document.getElementById('content').innerHTML = '<h1>Reel choisi</h1><p>Fixture locale, URL et vidéo réutilisées.</p><video id="portal"></video><div id="reader"><div id="track" role="dialog" aria-label="Lecteur du Reel"><article class="clip"><p>Glisser ici pour changer de Reel</p><a href="/reel/first/">Premier clip</a></article><article class="clip"><p>Deuxième clip</p><a href="/reel/second/">Clip suivant</a></article></div></div><p id="visible">Reel affiché : first</p><button id="auto">Avancer sans changer URL</button><button id="url-only">Changer URL uniquement</button><div role="dialog" aria-label="Commentaires"><h2>Commentaires</h2><div id="comments" role="region" aria-label="Liste des commentaires"><div style="height:800px">Défilement des commentaires autorisé.</div></div></div>';
        const track = document.getElementById('track');
        if (opaque) {
            document.getElementById('reader').style.height = '60vh';
            document.querySelector('#content > p').remove();
            document.querySelector('[aria-label=Commentaires]').style.display = 'none';
            document.getElementById('portal').remove();
            track.removeAttribute('role'); track.removeAttribute('aria-label');
            for (const card of track.children) {
                card.style.position = 'relative';
                card.querySelector('a').remove();
                let container = card;
                for (let n = 0; n < 12; n++) { const child = document.createElement('div'); child.style.height = '100%'; container.append(child); container = child; }
                const video = document.createElement('video'); video.style.cssText = 'height:100%;width:100%;position:absolute;inset:0;pointer-events:none'; container.append(video);
            }
        }
        track.addEventListener('scroll', () => document.getElementById('visible').textContent = 'Reel affiché : ' + (track.scrollTop > track.clientHeight / 2 ? 'second' : 'first'));
        document.getElementById('auto').onclick = () => track.scrollTop = track.clientHeight;
        document.getElementById('url-only').onclick = () => history.replaceState({}, '', '/reel/second/');
    }
    document.getElementById('content').innerHTML = '<h1>Page d’origine</h1><p>Fixture locale sans compte.</p><article><a id="chosen" href="/reel/first/"><img alt="Miniature du Reel">Ouvrir le Reel choisi</a><button id="like"><svg role="img" aria-label="J’aime" width="18" height="18"></svg>J’aime</button></article><input placeholder="Tester le clavier">';
    if (opaque) {
        const link = document.getElementById('chosen');
        const button = document.createElement('button'); button.id = 'chosen'; button.textContent = link.textContent;
        const thumbnail = document.createElement('img'); thumbnail.alt = 'Miniature'; button.append(thumbnail); link.replaceWith(button);
    }
    document.getElementById('like').onclick = () => document.getElementById('like').textContent = 'Aimé';
    if (touchOnly) document.getElementById('chosen').addEventListener('touchend', event => {event.preventDefault(); reader()});
    else document.getElementById('chosen').onclick = event => {event.preventDefault();reader()};
    </script></body></html>
    """.replacingOccurrences(of: "__TOUCH_ONLY__", with: touchOnly ? "true" : "false")
            .replacingOccurrences(of: "__OPAQUE__", with: opaque ? "true" : "false")
    }
}
#endif
