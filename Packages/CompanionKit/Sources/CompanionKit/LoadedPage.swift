import Foundation

/// The page a completed visit loaded, as the page script tells it (spec SB-9a).
public enum LoadedPage {
    /// The page script's `loaded`: the page's address, null when the server was not asked (Back from Turbo's cache).
    public static func url(message: Any) -> URL? {
        ((message as? [String: Any])?["loaded"] as? String).flatMap(URL.init(string:))
    }

    /// Path and query; the bare base URL is "/".
    public static func isSame(_ a: URL, _ b: URL) -> Bool {
        func path(_ url: URL) -> String { url.path().isEmpty ? "/" : url.path() }
        return path(a) == path(b) && a.query() == b.query()
    }
}
