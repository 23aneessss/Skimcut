import Foundation

enum Platform: String, CaseIterable, Identifiable {
    case instagram
    case youtube
    case snapchat

    var id: String { rawValue }
    var title: String {
        switch self {
        case .instagram: return "Instagram"
        case .youtube: return "YouTube"
        case .snapchat: return "Snapchat"
        }
    }
    var icon: String {
        switch self {
        case .instagram: return "bubble.left"
        case .youtube: return "play.rectangle"
        case .snapchat: return "bubble.left.and.bubble.right"
        }
    }
    var subtitle: String? {
        self == .snapchat ? "Connexion indisponible sur iPhone" : nil
    }
    var home: URL {
        switch self {
        case .instagram: return URL(string: "https://www.instagram.com/")!
        case .youtube: return URL(string: "https://m.youtube.com/")!
        case .snapchat: return URL(string: "https://www.snapchat.com/web/")!
        }
    }

    static let instagramInbox = URL(string: "https://www.instagram.com/direct/inbox/")!

    func owns(_ host: String) -> Bool {
        switch self {
        case .instagram:
            return ["instagram.com", "www.instagram.com"].contains(host)
        case .youtube:
            return ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host)
        case .snapchat:
            return ["snapchat.com", "www.snapchat.com", "web.snapchat.com"].contains(host)
        }
    }

    func allowsAuthentication(_ host: String) -> Bool {
        switch self {
        case .instagram:
            return host == "accountscenter.instagram.com"
        case .youtube:
            return host == "accounts.google.com"
        case .snapchat:
            return host == "accounts.snapchat.com"
        }
    }
}

struct FilterSettings: Codable {
    // V1 keeps the normal sites usable. Feed restrictions are an optional future mode.
    var hideInstagramFeed = false
    var hideYouTubeHome = false
}

enum NavigationDecision: Equatable {
    case allow
    case replace(URL)
    case block(String)
    case external(URL)
}

struct NavigationPolicy {
    let platform: Platform
    let settings: FilterSettings

    func decide(_ url: URL, selectedReelID: String? = nil) -> NavigationDecision {
        guard url.scheme == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else {
            return .block("Ce lien n’est pas pris en charge.")
        }
        if platform.allowsAuthentication(host) { return .allow }
        guard platform.owns(host) else { return .external(url) }
        let components = url.path.split(separator: "/").map(String.init)
        switch platform {
        case .instagram:
            if components.first == "p", let selectedReelID {
                if InstagramReel.postID(in: url) == selectedReelID { return .allow }
                return .block("Un seul Reel choisi à la fois. Retour à la page précédente.")
            }
            if InstagramReel.isViewer(url) {
                if let id = InstagramReel.id(in: url), id == selectedReelID { return .allow }
                return .block("Un seul Reel choisi à la fois. Retour à la page précédente.")
            }
            if components.isEmpty && settings.hideInstagramFeed {
                return .replace(Platform.instagramInbox)
            }
        case .youtube:
            if components.first == "shorts" {
                return .block("Les Shorts sont désactivés, y compris les liens partagés.")
            }
        case .snapchat:
            // Keep the account flow and chat routes intact. Discovery is a separate surface.
            let surface = components.first == "web" ? components.dropFirst().first : components.first
            if let surface, ["spotlight", "stories", "discover", "lenses", "map", "maps"].contains(surface) {
                return .block("Snapchat est limité aux conversations dans cette version.")
            }
            if let first = components.first,
               ["web", "chat", "accounts", "login", "signup", "auth", "oauth", "signin", "challenge", "two_factor", "ServiceLogin"].contains(first) {
                return .allow
            }
            // Public profiles and the marketing home are not part of conversations-only mode.
            return .replace(platform.home)
        }
        return .allow
    }
}

enum InstagramReel {
    static func id(in url: URL) -> String? {
        guard url.scheme == "https", let host = url.host?.lowercased(), Platform.instagram.owns(host),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443 else { return nil }
        var parts = url.path.split(separator: "/").map(String.init)
        if parts.count == 3, parts[0].range(of: "^[A-Za-z0-9_.]{1,30}$", options: .regularExpression) != nil,
           ["reel", "reels", "tv"].contains(parts[1]) { parts.removeFirst() }
        guard parts.count == 2, ["reel", "reels", "tv"].contains(parts[0]),
              parts[1].range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil else { return nil }
        return parts[1]
    }

    static func isViewer(_ url: URL) -> Bool {
        let parts = url.path.split(separator: "/").map(String.init)
        return parts.first.map { ["reel", "reels", "tv"].contains($0) } == true ||
            (parts.count >= 2 && parts[0].range(of: "^[A-Za-z0-9_.]{1,30}$", options: .regularExpression) != nil &&
             ["reel", "reels", "tv"].contains(parts[1]))
    }

    // A /p/ URL is not inherently a Reel. It is guarded only after an explicit
    // selection of a thumbnail/card with Reel semantics in the isolated script.
    static func postID(in url: URL) -> String? {
        guard url.scheme == "https", let host = url.host?.lowercased(), Platform.instagram.owns(host),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443 else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count == 2, parts[0] == "p",
              parts[1].range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil else { return nil }
        return parts[1]
    }
}

struct SingleReelSession {
    private(set) var id: String?
    private(set) var entered = false
    private(set) var blocked = false

    mutating func select(_ candidate: String, userInitiated: Bool) -> Bool {
        guard userInitiated, !blocked else { return false }
        if let id { return id == candidate }
        id = candidate
        return true
    }
    mutating func enter() { if id != nil { entered = true } }
    mutating func block() { blocked = true }
    mutating func clear() { self = SingleReelSession() }
}
