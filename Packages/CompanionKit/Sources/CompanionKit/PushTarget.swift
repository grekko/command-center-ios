import Foundation

/// What tapping an App Push or the Needs-you Card opens (spec AP-1…4, NC-6).
public enum PushTarget: Equatable, Sendable {
    /// A page of the Command Center, as a path relative to its base URL.
    case page(String)
    /// An absolute https link that opens outside the app (a Session's claude.ai Remote Control link).
    case external(URL)
    case dashboard

    /// The custom scheme the Needs-you Card links to; the app turns it back into a target.
    public static let scheme = "cc-ios"

    /// From an App Push's `userInfo`: `path` wins over `url`; anything invalid opens the dashboard.
    public init(userInfo: [AnyHashable: Any]) {
        if let path = Self.validPath(userInfo["path"] as? String) {
            self = .page(path)
        } else if let string = userInfo["url"] as? String, let url = URL(string: string),
                  url.scheme == "https", url.host() != nil {
            self = .external(url)
        } else {
            self = .dashboard
        }
    }

    /// What a tap on the Needs-you Card opens (NC-6, approved 2026-12-16): the Needs you tab, whatever the top entry is.
    public static let cardTap = PushTarget.page(AppTab.needsYouPath)

    /// From a `cc-ios://open` link's `path`.
    public init(path: String?) {
        self = Self.validPath(path).map { .page($0) } ?? .dashboard
    }

    /// From a `cc-ios://open?path=…` link; nil for any other URL.
    public init?(deepLink: URL) {
        guard deepLink.scheme == Self.scheme else { return nil }
        let path = URLComponents(url: deepLink, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "path" }?.value
        self.init(path: path)
    }

    public var deepLink: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = "open"
        if case .page(let path) = self { components.queryItems = [URLQueryItem(name: "path", value: path)] }
        return components.url!
    }

    /// A path that can only resolve to the Command Center itself: starts with one "/", no backslash, no whitespace.
    public static func validPath(_ path: String?) -> String? {
        guard let path, path.hasPrefix("/"), !path.hasPrefix("//"),
              !path.contains("\\"), !path.contains(where: \.isWhitespace),
              URLComponents(string: path)?.host == nil else { return nil }
        return path
    }

    /// The page to load for this target; `.external` has none in the app, so it shows the dashboard.
    public func url(base: URL) -> URL {
        guard case .page(let path) = self, let url = URL(string: path, relativeTo: base) else {
            return URL(string: "/", relativeTo: base)!.absoluteURL
        }
        return url.absoluteURL
    }

    /// AP-8: what a new Tab Bar, which starts on the first tab's root, routes to: the waiting target, else where the
    /// login landed. Nothing when that is the first tab's root itself (`firstTab`, its path).
    public static func routeAfterStart(pending: PushTarget?, landed: URL?, base: URL, firstTab: String) -> URL? {
        guard let url = pending.map({ $0.url(base: base) }) ?? landed,
              [AppTab(path: firstTab, title: "")].root(of: url.path()) == nil else { return nil }
        return url
    }
}
