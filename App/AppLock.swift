import CompanionKit
import LocalAuthentication
import UIKit

/// The App Lock (spec SB-23): a cover over the app whenever it is in the background, so the app switcher shows
/// no content, which stays up after five minutes away until Face ID or the passcode unlocks it. Its own window
/// above the app's, so pushes, Home Screen Actions and links route behind it and never take it down.
/// The state is persisted, so a relaunch after the app was killed in the background or while locked stays locked.
@MainActor
final class AppLock {
    static let shared = AppLock()

    private static let backgroundedKey = "appLock.backgroundedAt"
    private static let lockedKey = "appLock.locked"

    private var state: AppReturn
    /// While it is up, VoiceOver must not reach the page in the app's window below.
    private var cover: UIWindow? {
        didSet {
            let hidden = cover != nil
            for window in (cover ?? oldValue)?.windowScene?.windows ?? [] where window !== cover {
                window.accessibilityElementsHidden = hidden
            }
        }
    }
    /// Face ID's own sheet makes the scene resign and become active again: prompt once per return, not on every activation.
    private var prompted = false

    private init() {
        let defaults = UserDefaults.standard
        // No lock is ever set without a finite lockAfter (a simulator's Debug build, see DebugHooks): a lock saved earlier clears too.
        state = AppReturn(backgroundedAt: defaults.object(forKey: Self.backgroundedKey) as? Date,
                          locked: AppConfig.lockAfter.isFinite && defaults.bool(forKey: Self.lockedKey),
                          lockAfter: AppConfig.lockAfter)
    }

    /// On resigning active, not only in the background: the app switcher opened from inside the app snapshots it while
    /// merely inactive, and an app killed there never reaches the background. Control Center and system alerts show
    /// the cover too, until the app is active again.
    func willResignActive(_ scene: UIWindowScene) {
        state.enterBackground(at: .now)
        save()
        showCover(in: scene)
    }

    /// Whether the page should be refreshed (SB-22).
    func willEnterForeground(_ scene: UIWindowScene) -> Bool {
        let outcome = state.returnToForeground(at: .now)
        save()
        if outcome.lock {
            prompted = false
            showCover(in: scene)
        } else {
            cover = nil
        }
        return outcome.refresh
    }

    func didBecomeActive() {
        guard state.locked else {
            cover = nil
            return
        }
        guard !prompted else { return }
        prompted = true
        authenticate()
    }

    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            log.error("App Lock: can't authenticate: \(error?.localizedDescription ?? "-", privacy: .public)")
            // No passcode on this iPhone: nothing to unlock with, so no lock. Any other error keeps the cover and its button.
            if error?.code == LAError.passcodeNotSet.rawValue { unlock() }
            return
        }
        Task {
            do {
                try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                 localizedReason: String(localized: "lock.reason", defaultValue: "Unlock CC"))
                unlock()
            } catch {
                log.info("App Lock: not unlocked: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func unlock() {
        state.unlock()
        save()
        cover = nil
    }

    private func save() {
        UserDefaults.standard.set(state.backgroundedAt, forKey: Self.backgroundedKey)
        UserDefaults.standard.set(state.locked, forKey: Self.lockedKey)
    }

    private func showCover(in scene: UIWindowScene) {
        guard cover == nil else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.rootViewController = LockViewController { [weak self] in self?.authenticate() }
        window.isHidden = false
        cover = window
    }
}

private final class LockViewController: UIViewController {
    private let unlock: () -> Void

    init(unlock: @escaping () -> Void) {
        self.unlock = unlock
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LaunchBackground") ?? .systemBackground
        var configuration = UIButton.Configuration.filled()
        configuration.title = String(localized: "lock.unlock", defaultValue: "Unlock CC")
        configuration.image = UIImage(systemName: "faceid")
        configuration.imagePadding = 8
        configuration.buttonSize = .large
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.unlock() })
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }
}
