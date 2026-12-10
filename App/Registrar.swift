import ActivityKit
import CompanionKit
import UIKit
import UserNotifications
import WebKit

/// Keeps one native registration request in flight. CompanionKit owns the pending revisions;
/// ActivityKit, the web view's cookies and HTTP stay here (SB-7, SB-8, NC-2, NC-3).
@MainActor
final class Registrar {
    static let shared = Registrar()

    private var queue = RegistrationQueue()
    private var observedCards: Set<String> = []
    private var draining = false
    private var drainRequested = false
    private var cookieWrite: Task<Void, Never>?

    func start() {
        Task {
            for await token in Activity<NeedsYouAttributes>.pushToStartTokenUpdates {
                if DebugHooks.suppressPushToStart { continue }
                queue.setPushToStartToken(token)
                scheduleDrain()
            }
        }
        Task {
            for await activity in Activity<NeedsYouAttributes>.activityUpdates {
                observe(activity)
                scheduleDrain()
            }
        }
        Activity<NeedsYouAttributes>.activities.forEach(observe)
        Task {
            if await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }

    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            queue.signedInPageLoaded()
            scheduleDrain()
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                log.info("Asking for notification permission")
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
                if granted { UIApplication.shared.registerForRemoteNotifications() }
            }
        }
    }

    func didRegister(apnsToken token: Data) {
        // Change the expected identity before writing WebKit's cookie. Any report that starts
        // while the write is pending sees the old cookie and stays queued.
        queue.setAPNsToken(token)
        let previous = cookieWrite
        cookieWrite = Task {
            await previous?.value
            if let cookie = deviceCookie(apnsToken: token, base: AppConfig.base) {
                await WKWebsiteDataStore.default().httpCookieStore.setCookie(cookie)
            }
            scheduleDrain()
        }
    }

    func observe(_ activity: Activity<NeedsYouAttributes>) {
        guard observedCards.insert(activity.id).inserted else { return }
        Task {
            for await token in activity.pushTokenUpdates {
                log.info("Card \(activity.id, privacy: .public) update token")
                refreshRunningCards()
                queue.setCardToken(token, for: activity.id)
                scheduleDrain()
            }
        }
    }

    private func refreshRunningCards() {
        // ActivityKit can still list an ended or dismissed Card (NC-17).
        let ids = Set(Activity<NeedsYouAttributes>.activities
            .filter { [.active, .stale].contains($0.activityState) }.map(\.id))
        queue.setRunningCardIDs(ids)
    }

    private func scheduleDrain() { Task { await drain() } }

    private func drain() async {
        // A trigger that arrives while the running drain awaits its cookie snapshot asks it to look again.
        drainRequested = true
        guard !draining else { return }
        draining = true
        defer { draining = false }
        while drainRequested {
            drainRequested = false
            refreshRunningCards() // The device report's Card IDs are current at dispatch.
            let cookies = await NativeClient.cookies(for: AppConfig.base)
            let identity = deviceCookieValue(in: cookies, for: AppConfig.base)
            guard let report = queue.next(deviceCookie: identity) else { continue }
            drainRequested = true
            let request: URLRequest
            if let device = report.device {
                request = AppConfig.api.registerDevice(apnsToken: device.apnsToken,
                    environment: AppConfig.environment, pushToStartToken: device.pushToStartToken,
                    liveActivityIDs: device.liveActivityIDs, model: Self.model)
            } else if let card = report.card {
                request = AppConfig.api.registerLiveActivity(activityID: card.id, pushToken: card.token)
            } else { return }
            let result = await NativeClient.send(request, cookies: cookies)
            queue.complete(report, result: result)
        }
    }

    /// iPhone or iPad (NC-21).
    private static let model: DeviceModel = {
        var info = utsname()
        uname(&info)
        return DeviceModel(machine: withUnsafeBytes(of: info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) })
    }()
}
