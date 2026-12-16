import Foundation

/// Preloads the other tabs' pages one at a time once a signed-in page has rendered and the selected tab's page has
/// rendered or failed, so the Access login runs once (spec TB-20, ADR 0010). A tab that already has a page is skipped.
/// The Depot-App's (its ADR 0009). Keys are the tabs' paths.
public struct TabPreloader: Equatable, Sendable {
    /// Tabs whose page has rendered signed in.
    private var rendered: Set<String> = []
    /// Tabs whose last visit failed: not loading any more, but no proof of sign-in either.
    private var settled: Set<String> = []
    private var inFlight: String?
    private var attempted: Set<String> = []

    public init() {}

    /// A signed-in page rendered in `key` (nil for a sheet). If `key` was the in-flight preload, clears it so the
    /// next tab can start.
    public mutating func pageRendered(in key: String?) {
        guard let key else { return }
        rendered.insert(key)
        if key == inFlight { inFlight = nil }
    }

    /// A visit in `key` failed. Never enables preloading (a failed first page hasn't proved sign-in), but the tab no
    /// longer counts as loading for the selected-tab gate; if `key` was the in-flight preload, clears it so the
    /// remaining tabs can still preload.
    public mutating func visitFailed(in key: String?) {
        guard let key else { return }
        settled.insert(key)
        if key == inFlight { inFlight = nil }
    }

    /// A failed tab loads again ("Try again"): it counts as loading until it renders or fails, so no preload
    /// starts next to it.
    public mutating func visitStarted(in key: String?) {
        guard let key else { return }
        settled.remove(key)
    }

    /// Returns the next tab path to preload, in `tabs` order, or nil while no page has rendered, the selected tab's
    /// page is still loading (a tab tapped, routed or retried: one request at a time; one that failed isn't),
    /// a preload is already running, or every tab in `tabs` already has a page or was attempted.
    public mutating func next(tabs: [AppTab], selected: String, loaded: Set<String>) -> String? {
        let paths = Set(tabs.map(\.path))
        attempted.formIntersection(paths)
        if let current = inFlight, !paths.contains(current) { inFlight = nil }
        guard !rendered.isEmpty, rendered.contains(selected) || settled.contains(selected),
              inFlight == nil else { return nil }
        guard let tab = tabs.first(where: { !loaded.contains($0.path) && !attempted.contains($0.path) }) else {
            return nil
        }
        inFlight = tab.path
        attempted.insert(tab.path)
        return tab.path
    }
}
