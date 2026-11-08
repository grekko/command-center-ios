#if !DEBUG
import Foundation

// The Release counterparts of App/Debug: no overrides, no hooks.
extension AppConfig {
    static var debugBase: URL? { nil }
    static var debugAccess: URL? { nil }
    static var debugLockAfter: TimeInterval? { nil }
}

enum DebugHooks {
    @MainActor static func run() {}
}
#endif
