import Foundation

/// The Tab Bar's four tabs, left to right (spec tab-bar.md).
public enum TabArea: String, CaseIterable, Sendable {
    case needsYou, projects, chats, settings

    /// The page the tab starts on; a link to it switches to the tab (TB-3).
    public var rootPath: String {
        switch self {
        case .needsYou: "/needs_you"
        case .projects: "/"
        case .chats: "/chats"
        case .settings: "/settings"
        }
    }

    /// The tab whose root `path` is (a query or a trailing slash ignored), nil for any other page.
    public static func root(of path: String) -> TabArea? {
        var bare = Self.bare(path)
        if bare.count > 1, bare.hasSuffix("/") { bare.removeLast() }
        return allCases.first { $0.rootPath == bare }
    }

    /// The tab an entry point from outside the app opens `path` in (TB-7): the Needs you page in Needs you, chats in Chats, Log and Map in Settings,
    /// every other page in Projects.
    public init(path: String) {
        let bare = Self.bare(path)
        if let root = Self.root(of: bare) {
            self = root
        } else if bare.hasPrefix("/sessions/") {
            self = .chats
        } else if ["/log", "/map"].contains(bare) {
            self = .settings
        } else {
            self = .projects
        }
    }

    /// TB-3: the tab a link to `path`, proposed in the tab `from`, switches to, or nil when it stays a visit there.
    /// Not a tab's own start (its stack is empty) nor `/`'s `clear_all` in Projects, which already resets that tab.
    public static func switchTarget(path: String, clearAll: Bool, from: TabArea, stackEmpty: Bool) -> TabArea? {
        guard !stackEmpty, let area = root(of: path), !(clearAll && from == area) else { return nil }
        return area
    }

    /// The path without query or fragment; the bare base URL's empty path is `/`.
    private static func bare(_ path: String) -> String {
        let bare = String(path.prefix { $0 != "?" && $0 != "#" })
        return bare.isEmpty ? "/" : bare
    }
}
