import CompanionKit
@preconcurrency import HotwireNative
import OSLog
import UIKit
import UserNotifications

let log = Logger(subsystem: "de.grekko.cc-ios", category: "app")

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    static let proposalCategory = "PROPOSAL"
    static let approveAction = "APPROVE"
    static let dismissAction = "DISMISS"

    // Everything that can arrive before a scene exists is wired here: taps on App Pushes after a cold
    // launch, the background Push Actions and the Card's token wakeups.
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        #if DEBUG
        Hotwire.config.debugLoggingEnabled = true
        #endif
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // Approve first: the Apple Watch's double-tap runs a notification's first button (ADR 0005).
        let approve = UNNotificationAction(identifier: Self.approveAction,
                                           title: String(localized: "push.action.approve", defaultValue: "Approve"),
                                           options: [.authenticationRequired])
        let dismiss = UNNotificationAction(identifier: Self.dismissAction,
                                           title: String(localized: "push.action.dismiss", defaultValue: "Dismiss"),
                                           options: [.destructive, .authenticationRequired])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.proposalCategory, actions: [approve, dismiss], intentIdentifiers: []),
        ])
        Registrar.shared.start()
        DebugHooks.run()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Registrar.shared.didRegister(apnsToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        log.error("APNs registration failed: \(error.localizedDescription, privacy: .public)")
    }

    /// A Push Action on a Proposal, Approve (spec PA-3…5) or Dismiss (DP-3…5): runs without bringing the app to the front.
    private func decide(_ action: Decision, _ content: UNNotificationContent) async {
        let background = UIApplication.shared.beginBackgroundTask(withName: action.name)
        defer { UIApplication.shared.endBackgroundTask(background) }
        let id = NativeAPI.proposalID(userInfo: content.userInfo)
        let result: NativeAPI.Result = if let id { await NativeClient.send(action.request(id), isDecision: true) } else { .failed(nil) }
        log.info("\(action.name, privacy: .public) proposal \(id ?? -1) → \(String(describing: result), privacy: .public)")
        guard result != .ok else { return }

        // PA-4 / DP-4: never fail silently. Tapping this notice opens the Proposal's page.
        let notice = UNMutableNotificationContent()
        notice.title = action.failedTitle
        notice.body = String(format: action.failedBody, content.body)
        notice.threadIdentifier = content.threadIdentifier
        notice.userInfo = ["path": content.userInfo["path"] as? String ?? "/"]
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "\(action.name.lowercased())-failed-\(id ?? 0)", content: notice, trigger: nil))
    }

    private struct Decision: Sendable {
        let name: String
        let request: @Sendable (Int) -> URLRequest
        let failedTitle: String
        let failedBody: String

        static let approve = Decision(
            name: "Approve", request: { AppConfig.api.approveProposal(id: $0) },
            failedTitle: String(localized: "push.approve.failed.title", defaultValue: "Approve didn't go through"),
            failedBody: String(localized: "push.approve.failed.body", defaultValue: "%@. Open to approve it in the app."))
        static let dismiss = Decision(
            name: "Dismiss", request: { AppConfig.api.dismissProposal(id: $0) },
            failedTitle: String(localized: "push.dismiss.failed.title", defaultValue: "Dismiss didn't go through"),
            failedBody: String(localized: "push.dismiss.failed.body", defaultValue: "%@. Open to dismiss it in the app."))
    }
}

// Completion-handler variants: the async ones can't take UNNotification across into the main actor.
extension AppDelegate: @preconcurrency UNUserNotificationCenterDelegate {
    /// App Pushes show while the app is open, too (spec AP-7).
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        switch response.actionIdentifier {
        case Self.approveAction, Self.dismissAction:
            let action: Decision = response.actionIdentifier == Self.approveAction ? .approve : .dismiss
            Task {
                await decide(action, content)
                completionHandler()
            }
            return
        case UNNotificationDefaultActionIdentifier:
            AppRouter.shared.open(PushTarget(userInfo: content.userInfo))
        default:
            break
        }
        completionHandler()
    }
}
