import ActivityKit
import CompanionKit
import UIKit
import UserNotifications

/// The app's half of `ApproveOnCardIntent` (spec NC-12, NC-13): runs in the background, never brings the app forward.
enum CardApprove {
    /// Approvals sent and not yet answered: a second tap before the Card redraws sends nothing (NC-19), so its 409
    /// can't turn the first tap's "Approved" into "Already decided".
    @MainActor private static var inFlight: Set<NeedsYouState.Approval> = []

    /// `approval` is nil when the intent's parameters no longer fit a kind: nothing is sent, and the notice says so.
    @MainActor
    static func run(_ approval: NeedsYouState.Approval?, text: String, path: String) async {
        let stamp = NeedsYouState.ApproveStatus.timestamp(tappedAt: .now)
        let background = UIApplication.shared.beginBackgroundTask(withName: "Card Approve")
        defer { UIApplication.shared.endBackgroundTask(background) }
        if let approval {
            guard inFlight.insert(approval).inserted else { return }
            await mark(approval, .approving, stamp: stamp)
        }
        defer { approval.map { _ = inFlight.remove($0) } }
        let result: NativeAPI.Result = if let approval { await NativeClient.send(AppConfig.api.approve(approval), isDecision: true) } else { .failed(nil) }
        let name = approval.map { "\($0.kind.rawValue)-\($0.id)" } ?? "invalid"
        log.info("Card Approve \(name, privacy: .public) → \(String(describing: result), privacy: .public)")
        if let approval {
            await DebugHooks.serverUpdate(after: approval, stamp: stamp)
            await mark(approval, .init(after: result), stamp: stamp)
        }
        guard !result.isDone else { return } // the Command Center updates the Card itself
        await notifyFailure(text: text, path: path, id: "card-approve-failed-\(name)")
    }

    /// NC-13: an Approve never fails silently. Tapping this notice opens `path`.
    private static func notifyFailure(text: String, path: String, id: String) async {
        let notice = UNMutableNotificationContent()
        notice.title = String(localized: "push.approve.failed.title", defaultValue: "Approve didn't go through")
        notice.body = String(format: String(localized: "push.approve.failed.body", defaultValue: "%@. Open to approve it in the app."), text)
        notice.userInfo = ["path": path]
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: notice, trigger: nil))
    }

    /// NC-19: shows the tap's outcome on the Card at once. Only on a Card still showing this approval, so a newer
    /// update from the Command Center is never overwritten; its next update replaces the status. Stamped before the tap,
    /// so iOS also drops it when a push landed that this process doesn't see yet.
    private static func mark(_ approval: NeedsYouState.Approval, _ status: NeedsYouState.ApproveStatus, stamp: Date) async {
        for activity in Activity<NeedsYouAttributes>.activities where activity.content.state.topApprove == approval {
            var state = activity.content.state
            state.approveStatus = status
            await activity.update(ActivityContent(state: state, staleDate: activity.content.staleDate), timestamp: stamp)
        }
    }
}
