#if !DEBUG
import CompanionKit
import Foundation

// The Release counterparts of App/Debug: no overrides, no hooks.
extension AppConfig {
    static var debugBase: URL? { nil }
    static var debugAccess: URL? { nil }
    static var debugLockAfter: TimeInterval? { nil }
}

enum DebugHooks {
    static var suppressPushToStart: Bool { false }
    @MainActor static func run() {}
    static func serverUpdate(after approval: NeedsYouState.Approval, stamp: Date) async {}
}
#endif
