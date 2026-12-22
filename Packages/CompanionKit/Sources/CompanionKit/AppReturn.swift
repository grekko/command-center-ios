import Foundation

/// What returning to the app does: refresh the visible page after half a minute away (spec SB-22),
/// put up the App Lock after five minutes (SB-23). Once locked it stays locked until unlocked,
/// across trips out and back and across relaunches; the app persists `backgroundedAt` and `locked`.
/// Wall-clock time, so a phone asleep in a pocket counts; a clock set back counts as long away.
public struct AppReturn: Equatable, Sendable {
    public static let refreshAfter: TimeInterval = 30
    public static let defaultLockAfter: TimeInterval = 5 * 60

    public struct Outcome: Equatable, Sendable {
        public let refresh: Bool
        public let lock: Bool

        public init(refresh: Bool, lock: Bool) {
            self.refresh = refresh
            self.lock = lock
        }
    }

    /// When the app last went to the background; nil while it is in front.
    public private(set) var backgroundedAt: Date?
    public private(set) var locked: Bool
    public let lockAfter: TimeInterval

    public init(backgroundedAt: Date? = nil, locked: Bool = false, lockAfter: TimeInterval = defaultLockAfter) {
        self.backgroundedAt = backgroundedAt
        // An infinite lockAfter (Debug on a simulator, no passcode) never locks, so a lock saved earlier clears too.
        self.locked = locked && lockAfter.isFinite
        self.lockAfter = lockAfter
    }

    public mutating func enterBackground(at now: Date) {
        backgroundedAt = now
    }

    public mutating func returnToForeground(at now: Date) -> Outcome {
        defer { backgroundedAt = nil }
        guard let backgroundedAt else { return Outcome(refresh: false, lock: locked) }
        let away = now.timeIntervalSince(backgroundedAt)
        if lockAfter.isFinite, away < 0 || away >= lockAfter { locked = true }
        return Outcome(refresh: away < 0 || away >= Self.refreshAfter, lock: locked)
    }

    public mutating func unlock() {
        locked = false
    }
}

/// The two actions on a long press of the app's icon (spec SB-24).
public enum HomeScreenAction: String, Sendable {
    case needsYou = "de.grekko.cc-ios.needs-you"
    case newTask = "de.grekko.cc-ios.new-task"

    /// What an action opens: "Needs you" the Needs you page; ＋ Change Request the last Project's ＋ Change Request sheet, the dashboard if none is known. Nil for unknown types.
    public static func target(type: String, projectID: Int?) -> PushTarget? {
        switch Self(rawValue: type) {
        case .needsYou: .page("/needs_you")
        case .newTask: projectID.map { .page("/projects/\($0)/tasks/new") } ?? .dashboard
        case nil: nil
        }
    }

    /// The Project whose ＋ Change Request sheet `path` is, or nil.
    public static func newTaskProject(path: String) -> Int? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 5, parts[0].isEmpty, parts[1] == "projects", parts[3] == "tasks", parts[4] == "new" else { return nil }
        return Int(parts[2])
    }
}
