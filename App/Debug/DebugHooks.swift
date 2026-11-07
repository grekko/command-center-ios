#if DEBUG
import ActivityKit
import CompanionKit
import Foundation

// Debug-only test hooks (excluded from Release by EXCLUDED_SOURCE_FILE_NAMES "Debug*.swift").
// Launch arguments arrive through UserDefaults' argument domain.

extension AppConfig {
    /// `-baseURL http://localhost:4567`: the stub server instead of cc.grekko.de.
    static var debugBase: URL? { UserDefaults.standard.string(forKey: "baseURL").flatMap(URL.init(string:)) }

    /// The stub plays Cloudflare Access on 127.0.0.1 at the same port (`bin/stub-server`).
    static var debugAccess: URL? {
        guard let base = debugBase, base.host() == "localhost" else { return nil }
        return URL(string: "http://127.0.0.1:\(base.port ?? 80)")
    }
}

enum DebugHooks {
    /// `-startCard YES`: start a Needs-you Card locally, so its layout and token upload (NC-3)
    /// can be checked without the Command Center; update it with `xcrun simctl push`.
    @MainActor static func run() {
        guard UserDefaults.standard.bool(forKey: "startCard"), Activity<NeedsYouAttributes>.activities.isEmpty else { return }
        let state = NeedsYouState(count: 2, topTitle: "Command Center iOS · asks you",
                                  topBody: "Which entry should the Needs-you Card show on top?", topPath: "/projects/1")
        do {
            _ = try Activity.request(attributes: NeedsYouAttributes(), content: .init(state: state, staleDate: nil), pushType: .token)
        } catch {
            log.error("Card not started: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
