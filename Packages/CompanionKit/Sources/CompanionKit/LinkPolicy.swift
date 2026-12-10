import Foundation

/// Where a link opens (spec SB-5): the Command Center and its Cloudflare Access login inside the app,
/// every other site outside it, so claude.ai links reach the Claude app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable {
        case app
        /// The Access login, shown in the app's own login web view rather than a Hotwire screen.
        case accessLogin
        case external
    }

    /// The Cloudflare Access team domain that serves the login of cc.grekko.de.
    public static let access = URL(string: "https://grekko.cloudflareaccess.com")!

    public static func destination(of url: URL, base: URL, access: URL = access) -> Destination {
        if sameOrigin(url, base) { return url.path().hasPrefix("/cdn-cgi/access/") ? .accessLogin : .app }
        if sameOrigin(url, access) { return .accessLogin }
        return .external
    }

    /// SB-7: a load counts as signed in only by the URL the web view landed on, never the one requested: a cold boot
    /// redirected to the Access login is cancelled, fails and still reports its request finished, with no page (`nil`).
    public static func isSignedInLoad(landed: URL?, base: URL, access: URL = access) -> Bool {
        landed.map { destination(of: $0, base: base, access: access) == .app } ?? false
    }

    /// The schemes an `.external` link may open in another app; anything else (`javascript:`, `file:`, an app's own scheme) stays put.
    public static func opensOutside(_ url: URL) -> Bool {
        ["https", "http", "mailto", "tel"].contains(url.scheme?.lowercased() ?? "")
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme == b.scheme && a.host() == b.host() && a.port == b.port
    }
}
