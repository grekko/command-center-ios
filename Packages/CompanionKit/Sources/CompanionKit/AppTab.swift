import Foundation

/// A tab of the Tab Bar: one link of the Command Center's top navigation (`nav.main > a`), each with its own
/// Navigator (spec tab-bar.md, ADR 0010). Its path is its identity; the title is the web's text.
public struct AppTab: Hashable, Codable, Sendable {
    public let path: String
    public let title: String

    public init(path: String, title: String) {
        self.path = path
        self.title = title
    }

    public static let needsYouPath = "/needs_you"

    /// The tabs before any page has been read.
    public static let initial = [AppTab(path: "/epics", title: "Epics"), AppTab(path: needsYouPath, title: "Needs you"),
                                 AppTab(path: "/", title: "Projects"), AppTab(path: "/chats", title: "Chats"),
                                 AppTab(path: "/settings", title: "Settings")]

    /// The page has no symbol: the app's own for the known tabs, one neutral symbol for any other (ADR 0010).
    public var symbol: String {
        switch path {
        case "/epics": "flag"
        case Self.needsYouPath: "bell.badge"
        case "/": "folder"
        case "/chats": "bubble.left.and.bubble.right"
        case "/consumption": "chart.bar"
        case "/settings": "gearshape"
        default: "doc.text"
        }
    }

    /// The navigation bar's title (TB-22): a tab's first page (`tabTitle`, nil for every other page and sheet) shows the
    /// tab's name, since the dashboard's `<title>` is "(3) CC"; every other page its own, and an empty one keeps `current`.
    public static func barTitle(tabTitle: String?, pageTitle: String?, current: String?) -> String? {
        if let tabTitle { return tabTitle }
        guard let pageTitle, !pageTitle.isEmpty else { return current }
        return pageTitle
    }

    private static let defaultsKey = "tabs"

    /// The page script's `tabs: [{title, href}]` in the web's order, one per path. Nil when none is left: a page
    /// without the navigation leaves the tabs as they are.
    public static func list(message: Any, base: URL) -> [AppTab]? {
        guard let raw = (message as? [String: Any])?["tabs"] as? [Any] else { return nil }
        var seen: Set<String> = []
        let tabs = raw.compactMap { $0 as? [String: Any] }.compactMap { link -> AppTab? in
            guard let title = (link["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let url = (link["href"] as? String).flatMap(URL.init(string:)), LinkPolicy.sameOrigin(url, base)
            else { return nil }
            let path = normalized(url.path())
            // `//…` would resolve to another host.
            guard !path.hasPrefix("//"), seen.insert(path).inserted else { return nil }
            return AppTab(path: path, title: title)
        }
        return tabs.isEmpty ? nil : tabs
    }

    /// Without a trailing slash, `/` itself apart; the bare base URL's empty path is `/`.
    fileprivate static func normalized(_ path: String) -> String {
        if path.isEmpty { return "/" }
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    /// The list the last page had, so the Tab Bar is complete before the first page loads.
    public static func stored(in defaults: UserDefaults) -> [AppTab] {
        let tabs = defaults.data(forKey: defaultsKey).flatMap { try? JSONDecoder().decode([AppTab].self, from: $0) }
        return tabs.flatMap { $0.isEmpty ? nil : $0 } ?? initial
    }

    public static func store(_ tabs: [AppTab], in defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(tabs), forKey: defaultsKey)
    }

    /// TB-3: what a link to this tab's root shows: the link itself with a query, else the tab's start.
    public func rootURL(for link: URL, base: URL) -> URL {
        link.query() == nil ? url(base: base) : link
    }

    /// `/` starts at the bare base URL: `/` matches the `clear_all` rule, which shows nothing on an empty stack.
    public func url(base: URL) -> URL {
        path == "/" ? base : URL(string: path, relativeTo: base)!.absoluteURL
    }
}

extension [AppTab] {
    /// The tab the app opens on, and the one selected when the selected tab is gone: `/needs_you` if the list has it,
    /// else the first tab (ADR 0010).
    public var startTab: AppTab? { root(of: AppTab.needsYouPath) ?? first }

    /// The tab whose root `path` is (a query or a trailing slash ignored), nil for any other page.
    public func root(of path: String) -> AppTab? {
        let bare = AppTab.normalized(bare(path))
        return first { $0.path == bare }
    }

    /// The tab an entry point from outside the app opens `path` in (TB-7): its own when it is a tab's root, chats in
    /// Chats, Log and Map in Settings, `/needs_you/…` in Needs you, every other page in Projects; without that tab, the dashboard's, else the first.
    public func home(for path: String) -> AppTab {
        if let root = root(of: path) { return root }
        let bare = bare(path)
        let parent = bare.hasPrefix("/sessions/") ? "/chats" : bare.hasPrefix("\(AppTab.needsYouPath)/") ? AppTab.needsYouPath
            : ["/log", "/map"].contains(bare) ? "/settings" : "/"
        return root(of: parent) ?? root(of: "/") ?? self[0]
    }

    /// TB-3: the tab a link to `path` (`hasQuery`: it has one), proposed in the tab `from` whose stack holds `stackDepth` pages,
    /// switches to, or nil when it stays a visit there. Not a tab's own start (its stack is empty), nor `/`'s `clear_all`
    /// in its own tab, which already resets it, nor an in-page switch.
    public func switchTarget(path: String, hasQuery: Bool, clearAll: Bool, from: String, stackDepth: Int) -> AppTab? {
        guard stackDepth > 0, let tab = root(of: path), !(clearAll && from == tab.path),
              !isInPageSwitch(path: path, hasQuery: hasQuery, from: from, stackDepth: stackDepth) else { return nil }
        return tab
    }

    /// A link with a query to the root of the tab it is followed in, on a stack of just that root: the page's own
    /// switch (`/consumption?by=model`), shown in place. From a pushed page it is a TB-3 switch.
    public func isInPageSwitch(path: String, hasQuery: Bool, from: String, stackDepth: Int) -> Bool {
        hasQuery && stackDepth == 1 && root(of: path)?.path == from
    }

    /// The path without query or fragment; the bare base URL's empty path is `/`.
    private func bare(_ path: String) -> String {
        let bare = String(path.prefix { $0 != "?" && $0 != "#" })
        return bare.isEmpty ? "/" : bare
    }
}
