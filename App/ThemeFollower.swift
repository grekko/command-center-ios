import CompanionKit
import UIKit
import WebKit

/// Follows the Command Center's Theme, the `theme` cookie its Dashboard Settings set in the web views: the window's
/// light or dark, so the native titles stay readable on Linear's dark page, and the app's icon (spec SB-27, ADR 0007).
@MainActor
final class ThemeFollower: NSObject, WKHTTPCookieStoreObserver {
    static let shared = ThemeFollower()
    /// The last Theme seen, so a launch comes up in its light or dark before the cookie store answers.
    private static let lastKey = "lastTheme"

    private weak var window: UIWindow?
    private var settingIcon = false
    /// The Theme applied this launch; nil until the cookie store first answers.
    private var current: Theme?

    func attach(_ window: UIWindow) {
        self.window = window
        style(Theme(cookie: UserDefaults.standard.string(forKey: Self.lastKey)))
        WKWebsiteDataStore.default().httpCookieStore.add(self)
    }

    nonisolated func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        Task { @MainActor in self.apply() }
    }

    /// On each activation (the launch's too) and cookie change: iOS changes the icon only while the app is in front.
    func apply() {
        Task {
            let cookie = await NativeClient.cookies(for: AppConfig.base).first { $0.name == Theme.cookieName }
            let theme = Theme(cookie: cookie?.value)
            // Unchanged: nothing to do, unless an icon change is still owed (the app wasn't in front for it).
            guard theme != current || UIApplication.shared.alternateIconName != theme.iconName else { return }
            if theme != current {
                current = theme
                UserDefaults.standard.set(theme.rawValue, forKey: Self.lastKey)
                style(theme)
            }
            await setIcon(theme.iconName)
        }
    }

    private func style(_ theme: Theme) {
        window?.overrideUserInterfaceStyle = switch theme.appearance {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// iOS confirms every change with an alert, so only a real change, one at a time.
    private func setIcon(_ name: String?) async {
        let app = UIApplication.shared
        guard !settingIcon, app.supportsAlternateIcons, app.applicationState == .active, app.alternateIconName != name else { return }
        settingIcon = true
        defer { settingIcon = false }
        do {
            try await app.setAlternateIconName(name)
            log.info("icon: \(name ?? "primary", privacy: .public)")
        } catch where app.alternateIconName != name {
            log.error("icon \(name ?? "primary", privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        } catch {
            // iOS reports "missing error for invalidation" for some switches that do apply.
            log.info("icon: \(name ?? "primary", privacy: .public) (\(error.localizedDescription, privacy: .public))")
        }
    }
}
