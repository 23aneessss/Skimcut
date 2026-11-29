import XCTest
@testable import HorsFlux

final class NavigationPolicyTests: XCTestCase {
    func testEveryShortIsBlockedWithoutConvertingToRegularPlayer() {
        let policy = NavigationPolicy(platform: .youtube, settings: FilterSettings())
        for host in ["m.youtube.com", "www.youtube.com", "youtube.com"] {
            for path in ["/shorts", "/shorts/", "/shorts/S9_y89O3J5Y?feature=share"] {
                guard case .block = policy.decide(URL(string: "https://" + host + path)!) else {
                    return XCTFail("Every Shorts route must be blocked.")
                }
            }
        }
        XCTAssertEqual(policy.decide(URL(string: "https://m.youtube.com/results?search_query=swift")!), .allow)
        XCTAssertEqual(policy.decide(URL(string: "https://m.youtube.com/watch?v=S9_y89O3J5Y")!), .allow)
    }

    func testOnlySelectedInstagramReelIsAllowedAndStoriesStayNormal() {
        let policy = NavigationPolicy(platform: .instagram, settings: FilterSettings())
        let chosen = URL(string: "https://www.instagram.com/reel/first_clip/?share=1")!
        XCTAssertEqual(InstagramReel.id(in: chosen), "first_clip")
        let videoPost = URL(string: "https://www.instagram.com/p/first_clip/")!
        XCTAssertEqual(policy.decide(videoPost, selectedReelID: "first_clip"), .allow)
        XCTAssertEqual(policy.decide(URL(string: "https://www.instagram.com/p/ordinary_photo/")!), .allow)
        XCTAssertEqual(policy.decide(chosen, selectedReelID: "first_clip"), .allow)
        for path in ["/reel/next_clip/", "/reels/", "/reel/first_clip/extra/", "/p/next_clip/"] {
            guard case .block = policy.decide(URL(string: "https://www.instagram.com" + path)!, selectedReelID: "first_clip") else {
                return XCTFail("A selection must not authorize another clip or the discovery feed.")
            }
        }
        for path in ["/stories/friend/123/", "/direct/t/123/", "/explore/search/"] {
            XCTAssertEqual(policy.decide(URL(string: "https://www.instagram.com" + path)!), .allow)
        }
        XCTAssertNil(InstagramReel.id(in: URL(string: "https://www.instagram.com.attacker.example/reel/first_clip/")!))
    }

    func testProfilePrefixedReelRoutesUseTheSameSelectedIdentity() {
        let policy = NavigationPolicy(platform: .instagram, settings: FilterSettings())
        let first = URL(string: "https://www.instagram.com/public.account/reel/first/")!
        XCTAssertEqual(InstagramReel.id(in: first), "first")
        XCTAssertTrue(InstagramReel.isViewer(first))
        XCTAssertEqual(policy.decide(first, selectedReelID: "first"), .allow)
        for path in ["/public.account/reel/second/", "/public.account/reels/", "/public.account/reel/first/extra/"] {
            guard case .block = policy.decide(URL(string: "https://www.instagram.com" + path)!, selectedReelID: "first") else {
                return XCTFail("Prefixed routes must not bypass the single-clip policy")
            }
        }
    }

    func testReelSessionNeedsIntentAndCannotSwitchOrRenewAfterBlocking() {
        var session = SingleReelSession()
        XCTAssertFalse(session.select("first", userInitiated: false))
        XCTAssertTrue(session.select("first", userInitiated: true))
        session.enter()
        XCTAssertTrue(session.entered)
        XCTAssertFalse(session.select("second", userInitiated: true))
        XCTAssertTrue(session.select("first", userInitiated: true))
        session.block()
        XCTAssertFalse(session.select("first", userInitiated: true))
        session.clear()
        XCTAssertNil(session.id)
        XCTAssertTrue(session.select("second", userInitiated: true))
    }

    func testInstagramKeepsMessagesAndSearchAndBlocksReels() {
        let policy = NavigationPolicy(platform: .instagram, settings: FilterSettings())
        for path in ["/", "/direct/inbox/", "/direct/t/123/", "/explore/", "/accounts/login/"] {
            XCTAssertEqual(policy.decide(URL(string: "https://www.instagram.com" + path)!), .allow)
        }
        for path in ["/reels/", "/reel/abc/", "/tv/abc/"] {
            guard case .block = policy.decide(URL(string: "https://www.instagram.com" + path)!) else {
                return XCTFail("The viewer must be blocked.")
            }
        }
        XCTAssertEqual(Platform.instagram.home, URL(string: "https://www.instagram.com/")!)
    }

    func testV1PreservesBothHomesByDefaultAndOptionalInboxRedirectStillWorks() {
        let defaults = FilterSettings()
        XCTAssertFalse(defaults.hideInstagramFeed)
        XCTAssertFalse(defaults.hideYouTubeHome)
        XCTAssertEqual(NavigationPolicy(platform: .instagram, settings: defaults).decide(Platform.instagram.home), .allow)
        XCTAssertEqual(NavigationPolicy(platform: .youtube, settings: defaults).decide(Platform.youtube.home), .allow)
        let optional = FilterSettings(hideInstagramFeed: true, hideYouTubeHome: true)
        XCTAssertEqual(NavigationPolicy(platform: .instagram, settings: optional).decide(Platform.instagram.home), .replace(Platform.instagramInbox))
    }

    func testLookalikeHostsAndUntrustedSchemesDoNotEnterTheWebView() {
        let policy = NavigationPolicy(platform: .youtube, settings: FilterSettings())
        let lookalike = URL(string: "https://youtube.com.attacker.example/shorts/S9_y89O3J5Y")!
        XCTAssertEqual(policy.decide(lookalike), .external(lookalike))
        for value in ["http://m.youtube.com/", "javascript:alert(1)", "https://user:password@m.youtube.com/"] {
            guard case .block = policy.decide(URL(string: value)!) else {
                return XCTFail("Unsupported or credential-bearing URLs must be blocked.")
            }
        }
        XCTAssertEqual(policy.decide(URL(string: "https://accounts.google.com/ServiceLogin")!), .allow)
    }
}
