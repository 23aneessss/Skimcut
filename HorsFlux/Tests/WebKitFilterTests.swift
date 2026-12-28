import XCTest
import WebKit
@testable import HorsFlux

@MainActor
final class WebKitFilterTests: XCTestCase {
    private var fixtureWindow: UIWindow?
    private weak var previousKeyWindow: UIWindow?
    private var reelBridge: FixtureReelBridge?

    override func tearDown() {
        fixtureWindow?.isHidden = true
        fixtureWindow?.rootViewController = nil
        fixtureWindow = nil
        reelBridge = nil
        previousKeyWindow?.makeKey()
        super.tearDown()
    }

    private func load(platform: Platform, path: String, settings: FilterSettings = FilterSettings(),
                      selectedReelID: String? = nil, html: String) async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let source = try BrowserController.filterSource(platform: platform, settings: settings)
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(
            WKUserScript(source: BrowserController.routeHook, injectionTime: .atDocumentStart,
                         forMainFrameOnly: true, in: .page))
        configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart,
                         forMainFrameOnly: true, in: .defaultClient))
        if platform == .instagram {
            let bridge = FixtureReelBridge(selectedID: selectedReelID)
            reelBridge = bridge
            configuration.userContentController.addScriptMessageHandler(bridge, contentWorld: .defaultClient, name: "horsFluxReel")
        }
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
        let hook = try await web.evaluateJavaScript("Boolean(window.__hfRouteHook)") as? Bool
        XCTAssertEqual(hook, false)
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
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/direct/inbox/'); dispatchEvent(new PopStateEvent('popstate'))")
        try await waitFor("location.pathname === '/direct/inbox/' && !document.getElementById('horsflux-single-reel-block')", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/accounts/login/')")
        try await waitFor("!document.getElementById('horsflux-styles') && !document.getElementById('horsflux-single-reel-block')", in: web)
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
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        let recovery = try await web.evaluateJavaScript("document.querySelector('#horsflux-single-reel-block button').textContent") as? String
        XCTAssertEqual(recovery, "Revenir maintenant")
    }
    private let selectedReelHTML = """
        <html><head><meta name="viewport" content="width=device-width, initial-scale=1.0"></head><body>
        <article id="viewer"><video id="player" style="width:300px;height:240px" controls></video>
        <a href="/reel/first/">Publication choisie</a></article>
        <div id="comments" style="height:80px;overflow-y:auto"><div style="height:600px">Commentaires</div></div>
        <input id="reply"><button id="play">Lecture</button>
        </body></html>
        """

    func testSelectedReelCanStayAndChangeQueryButCannotAdvance() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/reels/first/?source=share')")
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/reel/second/')")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        XCTAssertTrue(reelBridge?.events.contains("block") == true)
        _ = try await web.evaluateJavaScript("document.querySelector('#horsflux-single-reel-block button').click()")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        // The button asks Swift to return to its stored origin, never accepts a page URL.
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(reelBridge?.events.contains("return") == true)
    }

    func testCommentsHorizontalMovementAndEditableKeysDoNotBlockChosenReel() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        let kept = try await web.evaluateJavaScript("""
            const comments = new WheelEvent('wheel', {deltaY:200,bubbles:true,cancelable:true});
            document.getElementById('comments').dispatchEvent(comments);
            const horizontal = new WheelEvent('wheel', {deltaX:200,deltaY:5,bubbles:true,cancelable:true});
            document.getElementById('player').dispatchEvent(horizontal);
            const key = new KeyboardEvent('keydown', {key:'ArrowDown',bubbles:true,cancelable:true});
            document.getElementById('reply').dispatchEvent(key);
            const play = new KeyboardEvent('keydown', {key:' ',bubbles:true,cancelable:true});
            document.getElementById('player').dispatchEvent(play);
            !comments.defaultPrevented && !horizontal.defaultPrevented && !key.defaultPrevented && !play.defaultPrevented &&
                !document.getElementById('horsflux-single-reel-block')
            """) as? Bool
        XCTAssertEqual(kept, true)
        XCTAssertFalse(reelBridge?.events.contains("block") == true)
    }

    func testVerticalWheelBlocksAndSmallMovementDoesNot() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("document.getElementById('player').dispatchEvent(new WheelEvent('wheel',{deltaY:4,bubbles:true,cancelable:true}))")
        let initial = try await web.evaluateJavaScript("Boolean(document.getElementById('horsflux-single-reel-block'))") as? Bool
        XCTAssertEqual(initial, false)
        _ = try await web.evaluateJavaScript("document.getElementById('player').dispatchEvent(new WheelEvent('wheel',{deltaY:160,bubbles:true,cancelable:true}))")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testSameURLCannotReplaceSelectedVideoWithNextMediaCard() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("""
            document.getElementById('viewer').remove();
            document.body.insertAdjacentHTML('afterbegin', '<article><video style="width:300px;height:240px"></video><a href="/reel/second/">Suivant</a></article>')
            """)
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testStoriesAndUntrustedScriptClicksDoNotAuthorizeAReel() async throws {
        let web = try await load(platform: .instagram, path: "/stories/friend/123/", html: """
            <html><body><a id="clip" href="/reel/first/">Reel partagé dans la Story</a>
            <button id="nextstory">Story suivante</button></body></html>
            """)
        let storyScroll = try await web.evaluateJavaScript("""
            const gesture = new WheelEvent('wheel',{deltaY:200,bubbles:true,cancelable:true});
            document.body.dispatchEvent(gesture);
            !gesture.defaultPrevented && !document.getElementById('horsflux-single-reel-block')
            """) as? Bool
        XCTAssertEqual(storyScroll, true)
        _ = try await web.evaluateJavaScript("""
            document.getElementById('clip').addEventListener('click', event => {
                event.preventDefault(); history.pushState({}, '', '/reel/first/');
            });
            document.getElementById('clip').click();
            """)
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        XCTAssertFalse(reelBridge?.events.contains("select") == true)
        let isolated = try await web.evaluateJavaScript("typeof window.__hfReelIntent === 'undefined' && !window.webkit?.messageHandlers?.horsFluxReel") as? Bool
        XCTAssertEqual(isolated, true)
    }

    func testReturningToOriginClearsBlockedStateAndBFCacheSelection() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/reel/second/')")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        reelBridge?.selectedID = nil
        reelBridge?.blocked = false
        _ = try await web.evaluateJavaScript("history.replaceState({}, '', '/direct/t/fixture/'); dispatchEvent(new Event('pageshow'))")
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'idle' && !document.getElementById('horsflux-single-reel-block')", in: web)
    }


    func testVerticalTouchBlocksButHorizontalAndCommentsTouchesRemainUsable() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        let allowed = try await web.callAsyncJavaScript("""
            // Build native TouchEvents when available. Dispatch in the guard's world: plain
            // Event expandos assigned in page world are intentionally not shared by WebKit.
            window.testGesture = (target,x,y,endX,endY) => {
                function send(name,cx,cy) {
                    let event;
                    if (typeof Touch === 'function' && typeof TouchEvent === 'function') {
                        const point = new Touch({identifier:1,target,clientX:cx,clientY:cy});
                        event = new TouchEvent(name,{bubbles:true,cancelable:true,touches:[point],targetTouches:[point],changedTouches:[point]});
                    } else {
                        event = new Event(name,{bubbles:true,cancelable:true});
                        Object.defineProperty(event,'touches',{value:[{clientX:cx,clientY:cy}]});
                    }
                    target.dispatchEvent(event); return event.defaultPrevented;
                }
                send('touchstart',x,y); const prevented = send('touchmove',endX,endY);
                target.dispatchEvent(new Event('touchend',{bubbles:true})); return prevented;
            };
            return !window.testGesture(document.getElementById('player'),200,200,320,205) &&
                !window.testGesture(document.getElementById('comments'),200,400,200,250) &&
                !document.getElementById('horsflux-single-reel-block');
            """, arguments: [:], in: nil, contentWorld: .defaultClient) as? Bool
        XCTAssertEqual(allowed, true)
        _ = try await web.callAsyncJavaScript("window.testGesture(document.getElementById('player'),200,300,200,180)", arguments: [:], in: nil, contentWorld: .defaultClient)
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testSelectedVideoPostUsesSameSingleClipProtectionWithoutChangingOrdinaryPhotos() async throws {
        let web = try await load(platform: .instagram, path: "/p/first/", selectedReelID: "first", html: selectedReelHTML.replacingOccurrences(of: "/reel/first/", with: "/p/first/"))
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/p/second/')")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testScrollablePortalDialogIsNotMistakenForComments() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: """
            <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head><body>
            <video style="width:300px;height:180px"></video>
            <div id="reader-overlay" role="dialog" aria-label="Lecteur du Reel" style="height:120px;overflow-y:auto"><div style="height:600px">Surface du lecteur</div></div>
            </body></html>
            """)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("document.getElementById('reader-overlay').dispatchEvent(new WheelEvent('wheel',{deltaY:200,bubbles:true,cancelable:true}))")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testScrollChangesCenteredClipWithoutURLOrVideoReplacement() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: """
            <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head><body style="margin:0">
            <video id="portal" style="position:fixed;inset:0;width:300px;height:200px"></video>
            <div id="track" style="position:relative;height:280px;overflow-y:scroll;scroll-snap-type:y mandatory">
                <article style="height:280px;scroll-snap-align:start"><a href="/reel/first/">Premier clip</a></article>
                <article style="height:280px;scroll-snap-align:start"><a href="/reel/second/">Second clip</a></article>
            </div></body></html>
            """)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        let before = try await web.evaluateJavaScript("Boolean(document.getElementById('horsflux-single-reel-block'))") as? Bool
        XCTAssertEqual(before, false)
        _ = try await web.evaluateJavaScript("document.getElementById('track').scrollTop = 280")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        let route = try await web.evaluateJavaScript("location.pathname") as? String
        XCTAssertEqual(route, "/reel/first/")
    }

    func testKnownReelDetectsScrollWithOneReusedVideoAndNoCardLinks() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: """
            <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
            <body style="margin:0"><div id="track" style="height:80vh;overflow-y:auto;scroll-snap-type:y mandatory">
            <div style="height:80vh;scroll-snap-align:start"><video style="position:sticky;top:0;width:100%;height:70vh"></video></div>
            <div style="height:80vh;scroll-snap-align:start">Clip suivant sans lien</div>
            </div></body></html>
            """)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("const track = document.getElementById('track'); track.scrollTop = track.clientHeight")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        let route = try await web.evaluateJavaScript("location.pathname") as? String
        XCTAssertEqual(route, "/reel/first/")
    }

    func testSecondReelRouteIsCaughtEvenWhenReplacedInTheSameFrame() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: selectedReelHTML)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("""
            history.replaceState({}, '', '/public.account/reel/second/');
            history.replaceState({}, '', '/reel/first/');
            """)
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testReelControlsFitWithinNarrowClippedPlayer() async throws {
        let web = try await load(platform: .instagram, path: "/reel/first/", selectedReelID: "first", html: """
            <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
            <body style="margin:0"><main id="panel" style="width:85vw;overflow:hidden">
            <div id="track" style="width:110vw;height:80vh;overflow-y:scroll;scroll-snap-type:y mandatory">
            <div style="height:80vh;scroll-snap-align:start;width:110vw;position:relative">
            <div style="width:110vw;position:relative">
            <video style="height:65vh;width:100%"></video>
            <button id="action" style="position:absolute;top:20px;right:4px">J’aime</button>
            </div></div><div style="height:80vh;scroll-snap-align:start"></div>
            </div></main></body></html>
            """)
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        try await waitFor("""
            document.querySelector('#action').getBoundingClientRect().right <=
            document.querySelector('#panel').getBoundingClientRect().right
            """, in: web)
    }

    private let opaqueReaderHTML = """
        <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
        <body style="margin:0"><div style="height:90vh;overflow-y:scroll;scroll-snap-type:y mandatory">
        <div style="height:90vh;scroll-snap-align:start"><video style="height:100%;width:100%"></video></div>
        <div style="height:90vh;scroll-snap-align:start"><video style="height:100%;width:100%"></video></div>
        </div></body></html>
        """

    func testIDLessReaderWithoutTrustedIntentFailsClosed() async throws {
        let web = try await load(platform: .instagram, path: "/direct/t/fixture/", html: opaqueReaderHTML)
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
        XCTAssertFalse(reelBridge?.events.contains("select") == true)
    }

    func testStoriesWithMultipleVideosAreNotTreatedAsReelReader() async throws {
        let web = try await load(platform: .instagram, path: "/stories/fixture/", html: opaqueReaderHTML)
        let blocked = try await web.evaluateJavaScript("Boolean(document.getElementById('horsflux-single-reel-block'))") as? Bool
        XCTAssertEqual(blocked, false)
        XCTAssertFalse(reelBridge?.events.contains("select") == true)
    }

    func testProfilePrefixedReaderBlocksNextClip() async throws {
        let web = try await load(platform: .instagram, path: "/public.account/reel/first/", selectedReelID: "first", html: selectedReelHTML.replacingOccurrences(of: "/reel/first/", with: "/public.account/reel/first/"))
        try await waitFor("document.documentElement.dataset.horsfluxReel === 'active'", in: web)
        _ = try await web.evaluateJavaScript("history.pushState({}, '', '/other.account/reel/second/')")
        try await waitFor("Boolean(document.getElementById('horsflux-single-reel-block'))", in: web)
    }

    func testMicrophonePermissionIsScopedToInstagramMessagesAndDeclared() {
        let origin = URL(string: "https://www.instagram.com/")!
        let conversation = URL(string: "https://www.instagram.com/direct/t/fixture/")!
        XCTAssertTrue(BrowserController.permitsMicrophone(platform: .instagram, origin: origin, page: conversation, isMainFrame: true))
        XCTAssertFalse(BrowserController.permitsMicrophone(platform: .instagram, origin: origin, page: conversation, isMainFrame: false))
        XCTAssertFalse(BrowserController.permitsMicrophone(platform: .instagram, origin: URL(string:"https://www.instagram.com.attacker.example/")!, page: conversation, isMainFrame: true))
        XCTAssertFalse(BrowserController.permitsMicrophone(platform: .instagram, origin: origin, page: Platform.instagram.home, isMainFrame: true))
        XCTAssertFalse(BrowserController.permitsMicrophone(platform: .youtube, origin: origin, page: conversation, isMainFrame: true))
        XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") as? String)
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

@MainActor
private final class FixtureReelBridge: NSObject, WKScriptMessageHandlerWithReply {
    var selectedID: String?
    var blocked = false
    var events: [String] = []
    init(selectedID: String?) { self.selectedID = selectedID }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let kind = (message.body as? [String: Any])?["kind"] as? String ?? "unknown"
        events.append(kind)
        if kind == "block" { blocked = true }
        replyHandler(["id": selectedID as Any? ?? NSNull(), "blocked": blocked], nil)
    }
}
