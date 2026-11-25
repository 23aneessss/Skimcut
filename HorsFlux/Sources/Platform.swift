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
        self == .snapchat ? "Conversations uniquement · expérimental" : nil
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

    func decide(_ url: URL) -> NavigationDecision {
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
            if let first = components.first, ["reel", "reels", "tv"].contains(first) {
                return .block("L’accès au lecteur Reels est bloqué.")
            }
            if components.isEmpty && settings.hideInstagramFeed {
                return .replace(Platform.instagramInbox)
            }
        case .youtube:
            if components.first == "shorts" {
                guard components.count == 2 else {
                    return .block("Le flux Shorts est bloqué.")
                }
                let id = components[1]
                let valid = id.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil
                guard valid else { return .block("Ce lien Shorts n’est pas reconnu.") }
                var target = URLComponents(string: "https://m.youtube.com/watch")!
                target.queryItems = [URLQueryItem(name: "v", value: id)]
                return .replace(target.url!)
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
