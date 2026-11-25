import XCTest
import WebKit
@testable import HorsFlux

@MainActor
final class WebKitFilterTests: XCTestCase {
    private var fixtureWindow: UIWindow?
    private weak var previousKeyWindow: UIWindow?

    override func tearDown() {
        fixtureWindow?.isHidden = true
        fixtureWindow?.rootViewController = nil
        fixtureWindow = nil
        previousKeyWindow?.makeKey()
        super.tearDown()
    }

    private func load(platform: Platform, path: String, settings: FilterSettings = FilterSettings(),
                      html: String) async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let source = try BrowserController.filterSource(platform: platform, settings: settings)
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: configuration)
        // WebKit throttles requestAnimationFrame in a detached view. Host fixtures like the app
        // so history-driven filtering exercises real rendering rather than a suspended frame queue.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        previousKeyWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        controller.view = webView
        window.rootViewController = controller
        window.makeKeyAndVisible()
        fixtureWindow = window
        let finished = expectation(description: "Fixture loaded in WebKit")
        let delegate = FixtureLoader { finished.fulfill() }
        webView.navigationDelegate = delegate
        let host = platform == .instagram ? "www.instagram.com" : "m.youtube.com"
        webView.loadHTMLString(html, baseURL: URL(string: "https://" + host + path))
        await fulfillment(of: [finished], timeout: 15)
        webView.navigationDelegate = nil
        return webView
    }

    func testInstagramNavHiddenWhileMessagePermalinkStaysVisible() async throws {
        let web = try await load(platform: .instagram, path: "/direct/inbox/", html: """
            <html><body><nav><a id="reels" href="/reels/">Reels</a>
            <a id="messages" href="/direct/inbox/">Messages</a></nav>
            <article><a id="shared" href="/reels/abc/">Lien reçu</a></article></body></html>
            """)
        let result = try await web.evaluateJavaScript("""
            ['reels','messages','shared'].map(id => getComputedStyle(document.getElementById(id)).display)
            """) as? [String]
        XCTAssertEqual(result?.first, "none")
        XCTAssertNotEqual(result?[1], "none")
        XCTAssertNotEqual(result?[2], "none")
    }

    func testYouTubeShortsShelfHiddenWhileSearchAndRegularVideoStayVisible() async throws {
        let web = try await load(platform: .youtube, path: "/results", html: """
            <html><body><input id="search">
            <ytm-pivot-bar-item-renderer id="shortstab" tab-identifier="FEshorts">Shorts</ytm-pivot-bar-item-renderer>
            <ytm-reel-shelf-renderer id="shelf">Shorts shelf</ytm-reel-shelf-renderer>
            <ytm-video-with-context-renderer id="normal">Regular video</ytm-video-with-context-renderer>
            </body></html>
            """)
        let result = try await web.evaluateJavaScript("""
            ['shortstab','shelf','search','normal'].map(id => getComputedStyle(document.getElementById(id)).display)
            """) as? [String]
        XCTAssertEqual(result?[0], "none")
        XCTAssertEqual(result?[1], "none")
        XCTAssertNotEqual(result?[2], "none")
        XCTAssertNotEqual(result?[3], "none")
    }

    func testScriptsDoNotChangeAuthenticationPages() async throws {
        let web = try await load(platform: .instagram, path: "/accounts/login/", html: """
            <html><body><nav><a id="reels" href="/reels/">Reels</a></nav>
            <input id="password" type="password"></body></html>
            """)
        let style = try await web.evaluateJavaScript("Boolean(document.getElementById('horsflux-styles'))") as? Bool
        XCTAssertEqual(style, false)
    }

    func testCurrentYouTubePivotWithoutHrefIsHiddenWhenInsertedLater() async throws {
        let web = try await load(platform: .youtube, path: "/results", html: """
            <html><body><input id="search"><video id="player" controls></video>
            <section id="comments"><span class="pivot-shorts">Texte ordinaire</span></section>
            </body></html>
            """)
        // Reduced public DOM observed in the simulator on 2026-11-23. No account data or SVG paths.
        // The live tab has neither href nor tab-identifier; pivot-shorts identifies its child.
        let result = try await web.evaluateJavaScript("""
            document.body.insertAdjacentHTML('beforeend', `
                <ytm-pivot-bar-renderer role="tablist">
                    <ytm-pivot-bar-item-renderer id="home"><div role="tab" class="pivot-bar-item-tab pivot-w2w">Accueil</div></ytm-pivot-bar-item-renderer>
                    <ytm-pivot-bar-item-renderer id="shorts"><div role="tab" class="pivot-bar-item-tab pivot-shorts"><c3-icon></c3-icon><div class="pivot-bar-item-title pivot-shorts">Vidéos courtes</div></div></ytm-pivot-bar-item-renderer>
                    <ytm-pivot-bar-item-renderer id="you"><div role="tab" class="pivot-bar-item-tab pivot-you">Vous</div></ytm-pivot-bar-item-renderer>
                </ytm-pivot-bar-renderer>`);
            ['shorts','home','you','search','player','comments'].map(id => getComputedStyle(document.getElementById(id)).display)
            """) as? [String]
        XCTAssertEqual(result?.count, 6)
        XCTAssertEqual(result?[0], "none")
        for display in result?.dropFirst() ?? [] { XCTAssertNotEqual(display, "none") }
    }

    private func waitFor(_ expression: String, in web: WKWebView) async throws {
        let deadline = Date().addingTimeInterval(4)
        while Date() < deadline {
            if try await web.evaluateJavaScript(expression) as? Bool == true { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        let state = try await web.evaluateJavaScript("""
            JSON.stringify({path:location.pathname, historyLength:history.length,
                styles:!!document.getElementById('horsflux-styles'),
                blocked:!!document.getElementById('horsflux-blocked'),
                home:document.documentElement.dataset.horsfluxHome})
            """)
        XCTFail("The filter did not reach the expected state: " + expression + "; fixture: " + String(describing: state))
    }

    func testCurrentYouTubeGridShelfHiddenWithoutHidingRegularGrid() async throws {
        // Current public search DOM: the cards are nested inside grid-shelf-view-model.
        // Hiding only the cards left a visible 36 px shelf on the live site.
        let web = try await load(platform: .youtube, path: "/results", html: """
            <html><body>
            <grid-shelf-view-model id="shortsgrid" class="ytGridShelfViewModelHost item">
                <div></div><div><ytm-shorts-lockup-view-model>Clip</ytm-shorts-lockup-view-model></div>
            </grid-shelf-view-model>
            <grid-shelf-view-model id="regulargrid" class="ytGridShelfViewModelHost item">
                <div></div><div><ytm-video-with-context-renderer id="video">Vidéo</ytm-video-with-context-renderer></div>
            </grid-shelf-view-model>
            <input id="search"><section id="comments">Commentaires</section>
            </body></html>
            """)
        let result = try await web.evaluateJavaScript("""
            ['shortsgrid','regulargrid','video','search','comments'].map(id => getComputedStyle(document.getElementById(id)).display)
            """) as? [String]
        XCTAssertEqual(result?[0], "none")
        for display in result?.dropFirst() ?? [] { XCTAssertNotEqual(display, "none") }
    }

    func testYouTubeHomeFilteringTracksHistoryAndPreservesSearchAndComments() async throws {
        let web = try await load(platform: .youtube, path: "/results",
                                 settings: FilterSettings(hideInstagramFeed: true, hideYouTubeHome: true), html: """
            <html><body><input id="search"><ytm-rich-item-renderer id="recommendation">Video</ytm-rich-item-renderer>
            <section id="comments">Comments</section><video id="player" controls></video></body></html>
            """)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/')")
        try await waitFor("getComputedStyle(document.getElementById('recommendation')).display === 'none'", in: web)
        let retained = try await web.evaluateJavaScript("""
            ['search','comments','player'].every(id => getComputedStyle(document.getElementById(id)).display !== 'none')
            """) as? Bool
        XCTAssertEqual(retained, true)
        // loadHTMLString has no real back/forward list (history.length remains 1).
        // Exercise the returning route and popstate here; verify actual Back on the live site.
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/results'); dispatchEvent(new PopStateEvent('popstate'))")
        try await waitFor("location.pathname === '/results' && getComputedStyle(document.getElementById('recommendation')).display !== 'none'", in: web)
    }

    func testDisablingYouTubeHomeFilterKeepsRecommendationsButStillHidesShorts() async throws {
        let web = try await load(platform: .youtube, path: "/", html: """
            <html><body><ytm-rich-item-renderer id="normal">Video</ytm-rich-item-renderer>
            <ytm-reel-shelf-renderer id="shorts">Clips</ytm-reel-shelf-renderer></body></html>
            """)
        let result = try await web.evaluateJavaScript("""
            ['normal','shorts'].map(id => getComputedStyle(document.getElementById(id)).display)
            """) as? [String]
        XCTAssertNotEqual(result?[0], "none")
        XCTAssertEqual(result?[1], "none")
    }

    func testInstagramHistoryBlocksViewerAndRestoresInboxAndAuthentication() async throws {
        let web = try await load(platform: .instagram, path: "/direct/inbox/", html: """
            <html><body><nav><a id="reels" href="/reels/">Reels</a></nav>
            <section id="messages">Messages</section><input id="password" type="password"></body></html>
            """)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/reel/fixture/')")
        try await waitFor("Boolean(document.getElementById('horsflux-blocked'))", in: web)
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/direct/inbox/'); dispatchEvent(new PopStateEvent('popstate'))")
        try await waitFor("location.pathname === '/direct/inbox/' && !document.getElementById('horsflux-blocked')", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/accounts/login/')")
        try await waitFor("!document.getElementById('horsflux-styles') && !document.getElementById('horsflux-blocked')", in: web)
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/direct/inbox/')")
        try await waitFor("Boolean(document.getElementById('horsflux-styles'))", in: web)
    }

    func testYouTubeHistoryBlocksBareShortsFeedAndRecoversToSearch() async throws {
        let web = try await load(platform: .youtube, path: "/results", html: "<html><body><input id='search'></body></html>")
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/shorts/')")
        try await waitFor("Boolean(document.getElementById('horsflux-blocked'))", in: web)
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/results')")
        try await waitFor("!document.getElementById('horsflux-blocked')", in: web)
    }

    func testInstagramV1KeepsHomeAndHidesDiscoveryOutsideNavWithoutHidingSharedClips() async throws {
        let web = try await load(platform: .instagram, path: "/", html: """
            <html><body><div id="bottom-bar">
              <a id="reels" href="/reels/">Reels</a>
              <a id="absolute" href="https://www.instagram.com/reels/?source=nav">Vidéos</a>
              <a id="singular" href="/reel/">Discover</a>
              <a id="messages" href="/direct/inbox/">Messages</a>
              <a id="search" href="/explore/search/">Recherche</a>
            </div>
            <article id="post">Publication habituelle</article>
            <section id="conversation"><a id="shared" href="/reel/fixture/">Clip reçu</a></section>
            <a id="otherhost" href="https://www.instagram.com.example/reels/">Autre site</a>
            </body></html>
            """)
        let raw = try await web.evaluateJavaScript("""
            ['reels','absolute','singular','messages','search','post','shared','otherhost'].map(id => getComputedStyle(document.getElementById(id)).display)
            """)
        let result = try XCTUnwrap(raw as? [String])
        XCTAssertEqual(Array(result.prefix(3)), ["none", "none", "none"])
        for display in result.dropFirst(3) { XCTAssertNotEqual(display, "none") }
        let path = try await web.evaluateJavaScript("location.pathname") as? String
        XCTAssertEqual(path, "/")
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/reel/fixture/')")
        try await waitFor("Boolean(document.getElementById('horsflux-blocked'))", in: web)
        let recovery = try await web.evaluateJavaScript("document.querySelector('#horsflux-blocked a').getAttribute('href')") as? String
        XCTAssertEqual(recovery, "/")
    }
}

@MainActor
private final class FixtureLoader: NSObject, WKNavigationDelegate {
    let finished: () -> Void
    init(finished: @escaping () -> Void) { self.finished = finished }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        XCTFail("Fixture navigation failed: " + error.localizedDescription)
        finished()
    }
}
