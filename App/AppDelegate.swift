import CompanionKit
@preconcurrency import HotwireNative
import OSLog
import UIKit
import UserNotifications

let log = Logger(subsystem: "de.grekko.cc-ios", category: "app")

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    // Everything that can arrive before a scene exists is wired here: taps on App Pushes after a cold
    // launch and the Card's token wakeups.
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        #if DEBUG
        Hotwire.config.debugLoggingEnabled = true
        #endif
        UNUserNotificationCenter.current().delegate = self
        // iOS keeps registered categories across updates: clears the PROPOSAL category (Approve, Dismiss) that
        // builds before ADR 0005 was superseded registered, so an old Proposal push shows no dead buttons.
        UNUserNotificationCenter.current().setNotificationCategories([])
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
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            AppRouter.shared.open(PushTarget(userInfo: response.notification.request.content.userInfo))
        }
        completionHandler()
    }
}
