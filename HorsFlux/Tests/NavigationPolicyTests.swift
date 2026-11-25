import XCTest
@testable import HorsFlux

final class NavigationPolicyTests: XCTestCase {
    func testShortCanUseRegularPlayerAndBareFeedIsBlocked() {
        let policy = NavigationPolicy(platform: .youtube, settings: FilterSettings())
        XCTAssertEqual(policy.decide(URL(string: "https://m.youtube.com/shorts/S9_y89O3J5Y")!),
                       .replace(URL(string: "https://m.youtube.com/watch?v=S9_y89O3J5Y")!))
        guard case .block = policy.decide(URL(string: "https://m.youtube.com/shorts/")!) else {
            return XCTFail("The endless Shorts feed must be blocked.")
        }
        XCTAssertEqual(policy.decide(URL(string: "https://m.youtube.com/results?search_query=swift")!), .allow)
        XCTAssertEqual(policy.decide(URL(string: "https://m.youtube.com/watch?v=S9_y89O3J5Y")!), .allow)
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
