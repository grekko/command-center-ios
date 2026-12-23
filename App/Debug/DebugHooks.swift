#if DEBUG
import ActivityKit
import CompanionKit
import Foundation

// Debug-only test hooks (excluded from Release by EXCLUDED_SOURCE_FILE_NAMES "Debug*.swift").
// Launch arguments arrive through UserDefaults' argument domain.

extension AppConfig {
    /// Defaults key `baseURL` (`xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>`): the stub server instead of cc.grekko.de.
    static var debugBase: URL? { UserDefaults.standard.string(forKey: "baseURL").flatMap(URL.init(string:)) }

    /// The stub plays Cloudflare Access on 127.0.0.1 at the same port (`bin/stub-server`).
    static var debugAccess: URL? {
        guard let base = debugBase, base.host() == "localhost" else { return nil }
        return URL(string: "http://127.0.0.1:\(base.port ?? 80)")
    }
}

extension AppConfig {
    /// `lockAfter <seconds>`: a shorter App Lock timeout than five minutes (SB-23). On a simulator, which has no
    /// passcode to unlock with, no App Lock unless it is set (`.infinity`: never away long enough).
    static var debugLockAfter: TimeInterval? {
        let seconds = UserDefaults.standard.double(forKey: "lockAfter")
        if seconds > 0 { return seconds }
        #if targetEnvironment(simulator)
        return .infinity
        #else
        return nil
        #endif
    }
}

enum DebugHooks {
    /// `-suppressPushToStart YES`: exercise App Push registration before a push-to-start token.
    static var suppressPushToStart: Bool { UserDefaults.standard.bool(forKey: "suppressPushToStart") }

    /// `-startCard YES`: start a Needs-you Card locally, so its layout and token upload (NC-3)
    /// can be checked without the Command Center; update it with `xcrun simctl push`.
    /// `-restartCard YES` with it: end the running Cards first, e.g. to tap a fresh Approve again (NC-19).
    @MainActor static func run() {
        // bin/check scans for this line: it marks a binary that holds the Debug hooks, also once stripped.
        log.debug("cc-debug-hooks-compiled")
        guard UserDefaults.standard.bool(forKey: "startCard") else { return }
        guard UserDefaults.standard.bool(forKey: "restartCard") else { return startCard() }
        Task {
            for activity in Activity<NeedsYouAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
            startCard()
        }
    }

    /// `-cardServerUpdate stamped|unstamped`: plays the Command Center's update (the next entry, stamped now) landing
    /// before the app's "Approved" mark, then writes that mark as a stale read would (the old entry, past the
    /// guard), with the tap's stamp or with none. Stamped, the Card must show the next entry; unstamped, it sticks.
    /// `-cardServerUpdate after`: the update lands 2 s after the mark, as from the Command Center today.
    static func serverUpdate(after approval: NeedsYouState.Approval, stamp: Date) async {
        guard let mode = UserDefaults.standard.string(forKey: "cardServerUpdate"),
              let activity = Activity<NeedsYouAttributes>.activities.first else { return }
        let old = activity.content.state
        let next = ActivityContent(state: NeedsYouState(count: max(old.count - 1, 1), topTitle: "Command Center iOS · next entry",
                                                        topBody: "echo next", topPath: "/needs_you/popovers/popover_command_approval_request_8",
                                                        topApprove: .init(kind: "command_request", id: "8", digest: "ef56")),
                                   staleDate: nil)
        if mode == "after" {
            Task { try? await Task.sleep(for: .seconds(2)); await activity.update(next, timestamp: .now) }
            return
        }
        await activity.update(next, timestamp: .now)
        var stale = old
        stale.approveStatus = .approved
        if mode == "stamped" {
            await activity.update(ActivityContent(state: stale, staleDate: nil), timestamp: stamp)
        } else {
            await activity.update(ActivityContent(state: stale, staleDate: nil))
        }
        log.info("cardServerUpdate \(mode, privacy: .public): Card now shows \(activity.content.state.topTitle, privacy: .public)")
    }

    @MainActor private static func startCard() {
        log.info("startCard: \(Activity<NeedsYouAttributes>.activities.count) running, enabled \(ActivityAuthorizationInfo().areActivitiesEnabled)")
        guard Activity<NeedsYouAttributes>.activities.isEmpty else { return }
        // `-cardApprove YES`: a waiting Session's permission prompt; `-cardApprove command`: a Command Approval Request (NC-11);
        // `-cardApprove refused`: the prompt of the Session whose Approve bin/stub-server refuses (NC-13).
        var state = switch UserDefaults.standard.string(forKey: "cardApprove") {
        case "command":
            NeedsYouState(count: 2, topTitle: "Command Center iOS · wants to run a command",
                          topBody: "cd /Users/operator/scm/command-center-ios && xcodegen generate · tap to see all",
                          topPath: "/needs_you/popovers/popover_command_approval_request_7",
                          topWhy: "the sandbox refused writing .claude/settings.json; needed to add a permission rule so xcodegen can run in this worktree",
                          topApprove: .init(kind: "command_request", id: "7", digest: "cd34"))
        case "YES":
            NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you",
                          topBody: "Bash: git -C /Users/operator/scm/command-center-ios push origin worktree-add-live-activity-approve-5298",
                          topPath: "/sessions/0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f/chat",
                          topWhy: "Show top_why on the Needs-you Card: the why of a Command Approval Request, or the Session's title for a prompt",
                          topApprove: .init(kind: "permission_prompt", id: "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", digest: "ab12"))
        case "refused":
            NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you", topBody: "Bash: git push",
                          topPath: "/sessions/00000000-0000-4000-8000-000000000422/chat",
                          topApprove: .init(kind: "permission_prompt", id: "00000000-0000-4000-8000-000000000422", digest: "ab12"))
        default:
            NeedsYouState(count: 2, topTitle: "Command Center iOS · needs you",
                          topBody: "Worker proposer-38d5: Propose the next Improvement",
                          topPath: "/sessions/00000000-0000-4000-8000-000000000011/chat")
        }
        // `-cardStatus approving|approved|already_decided|failed`: the Card as it looks after an Approve tap (NC-19).
        state.approveStatus = UserDefaults.standard.string(forKey: "cardStatus").flatMap(NeedsYouState.ApproveStatus.init(rawValue:))
        // `-cardWhy NO`: without `top_why`, as from a Command Center that doesn't send it (NC-20).
        if UserDefaults.standard.string(forKey: "cardWhy") == "NO" { state.topWhy = nil }
        do {
            let activity = try Activity.request(attributes: NeedsYouAttributes(), content: .init(state: state, staleDate: nil), pushType: .token)
            log.info("Card started locally: \(activity.id, privacy: .public)")
            Registrar.shared.observe(activity) // activityUpdates yields only Cards started from outside the app
        } catch {
            log.error("Card not started: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
