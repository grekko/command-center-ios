import ActivityKit
import CompanionKit
import UIKit
import UserNotifications
import WebKit

/// Asks for notification permission and keeps the Command Center's copy of this iPhone's tokens current:
/// the APNs device token, the Needs-you Card's push-to-start token and each running Card's update token
/// (spec SB-7, NC-2, NC-3). Anything that couldn't be sent waits for the next signed-in page load.
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var apnsToken: Data?
    private var pushToStartToken: Data?
    private var deviceSent = false
    private var pendingCards: [String: Data] = [:]
    private var observedCards: Set<String> = []

    /// From launch: observe the Card tokens, which iOS may hand over in a background launch.
    func start() {
        Task {
            for await token in Activity<NeedsYouAttributes>.pushToStartTokenUpdates {
                pushToStartToken = token
                if apnsToken != nil { await sendDevice() }
            }
        }
        Task {
            for await activity in Activity<NeedsYouAttributes>.activityUpdates { observe(activity) }
        }
        Activity<NeedsYouAttributes>.activities.forEach(observe)
        Task {
            if await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }

    /// A page of the Command Center loaded, so the Access cookie is fresh: ask for permission the first
    /// time, and resend whatever failed before.
    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
                if granted { UIApplication.shared.registerForRemoteNotifications() }
                return
            }
            if apnsToken != nil, !deviceSent { await sendDevice() }
            for (id, token) in pendingCards { await sendCard(id: id, token: token) }
        }
    }

    func didRegister(apnsToken token: Data) {
        apnsToken = token
        Task {
            // NC-22: Dashboard Settings reads it to know which registered device views it.
            if let cookie = deviceCookie(apnsToken: token, base: AppConfig.base) {
                await WKWebsiteDataStore.default().httpCookieStore.setCookie(cookie)
            }
            await sendDevice()
        }
    }

    func observe(_ activity: Activity<NeedsYouAttributes>) {
        guard observedCards.insert(activity.id).inserted else { return }
        Task {
            for await token in activity.pushTokenUpdates {
                log.info("Card \(activity.id, privacy: .public) update token")
                await sendCard(id: activity.id, token: token)
            }
        }
    }

    private func sendDevice() async {
        guard let apnsToken else { return }
        // `activities` can still list a Card that ended or was dismissed (NC-17).
        let running = Activity<NeedsYouAttributes>.activities.filter { [.active, .stale].contains($0.activityState) }
        let request = AppConfig.api.registerDevice(apnsToken: apnsToken, environment: AppConfig.environment,
                                                   pushToStartToken: pushToStartToken, liveActivityIDs: running.map(\.id),
                                                   model: Self.model)
        deviceSent = await NativeClient.send(request) == .ok
    }

    /// NC-21: the hardware identifier, since iOS reports an iPhone-only app on an iPad as running on an iPhone.
    private static let model: DeviceModel = {
        var info = utsname()
        uname(&info)
        return DeviceModel(machine: withUnsafeBytes(of: info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) })
    }()

    private func sendCard(id: String, token: Data) async {
        let ok = await NativeClient.send(AppConfig.api.registerLiveActivity(activityID: id, pushToken: token)) == .ok
        pendingCards[id] = ok ? nil : token
    }
}
