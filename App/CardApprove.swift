import CompanionKit
import UIKit

/// The app's half of `ApproveOnCardIntent` (spec NC-12, NC-13): runs in the background, never brings the app forward.
enum CardApprove {
    /// `approval` is nil when the intent's parameters no longer fit a kind: nothing is sent, and the notice says so.
    @MainActor
    static func run(_ approval: NeedsYouState.Approval?, text: String, path: String) async {
        let background = UIApplication.shared.beginBackgroundTask(withName: "Card Approve")
        defer { UIApplication.shared.endBackgroundTask(background) }
        let result: NativeAPI.Result = if let approval { await NativeClient.send(AppConfig.api.approve(approval), isDecision: true) } else { .failed(nil) }
        let name = approval.map { "\($0.kind.rawValue)-\($0.id)" } ?? "invalid"
        log.info("Card Approve \(name, privacy: .public) → \(String(describing: result), privacy: .public)")
        guard result != .ok else { return } // the Command Center updates the Card itself
        await AppDelegate.notifyFailure(
            title: String(localized: "push.approve.failed.title", defaultValue: "Approve didn't go through"),
            body: String(format: String(localized: "push.approve.failed.body", defaultValue: "%@. Open to approve it in the app."), text),
            thread: "", path: path, id: "card-approve-failed-\(name)")
    }
}
