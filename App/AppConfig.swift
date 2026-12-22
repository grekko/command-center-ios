import CompanionKit
import Foundation

/// Where the app points. Release builds always use cc.grekko.de; Debug builds can be pointed at
/// the local stub (`bin/stub-server`) with `xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>`.
enum AppConfig {
    static let base: URL = debugBase ?? URL(string: "https://cc.grekko.de")!
    static let access: URL = debugAccess ?? LinkPolicy.access
    static let api = NativeAPI(base: base)
    /// Debug builds take `defaults write de.grekko.cc-ios lockAfter <seconds>` to check the App Lock quickly.
    /// A simulator's Debug build has no App Lock without `lockAfter` (see DebugHooks).
    static let lockAfter: TimeInterval = debugLockAfter ?? AppReturn.defaultLockAfter

    #if DEBUG
    static let environment = NativeAPI.Environment.sandbox
    #else
    static let environment = NativeAPI.Environment.production
    #endif

    static func destination(of url: URL) -> LinkPolicy.Destination {
        LinkPolicy.destination(of: url, base: base, access: access)
    }
}
