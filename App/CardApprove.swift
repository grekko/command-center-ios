import CompanionKit
import UIKit

/// The app's half of `ApproveOnCardIntent` (spec NC-12, NC-13): runs in the background, never brings the app forward.
enum CardApprove {
    @MainActor
    static func run(sessionID: String, digest: String, text: String, path: String) async {
        let background = UIApplication.shared.beginBackgroundTask(withName: "Card Approve")
        defer { UIApplication.shared.endBackgroundTask(background) }
        let request = AppConfig.api.approveSession(id: sessionID, digest: digest)
        let result: NativeAPI.Result = if let request { await NativeClient.send(request, isDecision: true) } else { .failed(nil) }
        log.info("Card Approve session \(sessionID, privacy: .public) → \(String(describing: result), privacy: .public)")
        guard result != .ok else { return } // the Command Center updates the Card itself
        await AppDelegate.notifyFailure(
            title: String(localized: "push.approve.failed.title", defaultValue: "Approve didn't go through"),
            body: String(format: String(localized: "push.approve.failed.body", defaultValue: "%@. Open to approve it in the app."), text),
            thread: "", path: path, id: "card-approve-failed-\(sessionID)")
    }
}
