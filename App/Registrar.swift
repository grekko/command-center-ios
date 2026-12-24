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
    private var asking = false
    private var keyboardIsClosing = false
    private var keyboardClosed: CheckedContinuation<Void, Never>?

    /// Called from launch, or the closing after Sign in is missed. Tracks only the closing
    /// (`keyboardWillHide` to `keyboardDidHide`), never "up": iOS posts an extra `keyboardDidHide` before the real one.
    func watchKeyboard() {
        for (name, closing) in [(UIResponder.keyboardWillHideNotification, true), (UIResponder.keyboardDidHideNotification, false),
                                (UIResponder.keyboardWillShowNotification, false)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    self.keyboardIsClosing = closing
                    if !closing { self.resumeKeyboardWait() }
                }
            }
        }
    }

    private func resumeKeyboardWait() {
        keyboardClosed?.resume()
        keyboardClosed = nil
    }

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
        Task { _ = await pushStep(mayAsk: false) } // also a background launch, which no scene reaches
    }

    /// The scene became active, which iOS does when the permission alert closes: "Allow" tapped after reopening the
    /// app ends here, 430 ms after `requestAuthorization` answered, with the status already `.authorized`.
    func appBecameActive() {
        Task { _ = await pushStep(mayAsk: false) }
    }

    /// The one place that turns the permission into a step (spec SB-7): registers when allowed and no APNs token has
    /// arrived in this launch. `.ask` comes back only when `mayAsk` (a signed-in page) and no question is open;
    /// `asking` is set before the caller's next suspension.
    private func pushStep(mayAsk: Bool) async -> PushStep {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        let step = queue.pushStep(permission: NotificationPermission(status), asking: asking || !mayAsk)
        switch step {
        case .register:
            log.info("Allowed, no APNs token yet: registering")
            UIApplication.shared.registerForRemoteNotifications()
        case .ask: asking = true
        case .none: break
        }
        return step
    }

    func signedInPageLoaded() {
        Task {
            await NativeClient.keepAccessCookie()
            queue.signedInPageLoaded()
            scheduleDrain()
            let center = UNUserNotificationCenter.current()
            // Every signed-in page lands here: it asks while the permission is undecided (one wait and one question at a
            // time, a later page may ask again once this one has ended) and registers again while no token has arrived,
            // which retries a registration iOS never answered (offline launch).
            guard await pushStep(mayAsk: true) == .ask else { return }
            defer { asking = false }
            // The question while the keyboard is still closing after the PIN stops the closing. Linus Tracker iOS showed the
            // keyboard's bar staying over the tab bar and the last tab ignoring taps; CC's bar stayed off-screen (10 of 10 runs
            // that left one) and the tab still worked. Wait only while it closes: with no keyboard up the question comes at once.
            if keyboardIsClosing {
                await withCheckedContinuation { continuation in
                    keyboardClosed = continuation
                    Task { // never wait for a `keyboardDidHide` that doesn't come (the app left the screen mid-closing)
                        try? await Task.sleep(for: .seconds(2))
                        resumeKeyboardWait()
                    }
                }
            }
            log.info("Asking for notification permission")
            // `granted` can be `false` for "Allow" with the status still undecided for about 100 ms: `appBecameActive` registers then.
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            log.info("Notification permission answered: granted \(granted)")
            _ = await pushStep(mayAsk: false)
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

private extension NotificationPermission {
    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .authorized: self = .authorized
        default: self = .other
        }
    }
}
