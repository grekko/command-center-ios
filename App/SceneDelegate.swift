import CompanionKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    /// The launch's own page is still loading: nothing to refresh yet.
    private var launched = false

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        Self.configureHotwire()
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        // A tap on the Needs-you Card that launched the app (spec NC-6).
        if let link = connectionOptions.urlContexts.first?.url, let target = PushTarget(deepLink: link) {
            AppRouter.shared.open(target)
        }
        // A Home Screen Action that launched the app (spec SB-24).
        if let item = connectionOptions.shortcutItem { HomeScreenActions.perform(item) }
        HomeScreenActions.install()
        // Visible first: a sheet routed while the window is hidden (a Card's link that launched the app) never appears.
        window.makeKeyAndVisible()
        AppRouter.shared.attach(window)
        ThemeFollower.shared.attach(window)
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(HomeScreenActions.perform(shortcutItem))
    }

    func sceneWillResignActive(_ scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene else { return }
        AppLock.shared.willResignActive(windowScene)
    }

    /// Also runs once at launch, before the first frame: a relaunch after five minutes away comes up locked.
    func sceneWillEnterForeground(_ scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene else { return }
        if AppLock.shared.willEnterForeground(windowScene), launched { AppRouter.shared.refreshVisiblePage() }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        launched = true
        Registrar.shared.appBecameActive()
        AppLock.shared.didBecomeActive()
        ThemeFollower.shared.apply()
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        if let link = contexts.first?.url, let target = PushTarget(deepLink: link) {
            AppRouter.shared.open(target)
        }
    }

    private static func configureHotwire() {
        // The Command Center hides its top navigation only for this token, so an older build keeps it (ADR 0010).
        Hotwire.config.applicationUserAgentPrefix = "CC-App native-nav/1;"
        Hotwire.config.makeCustomWebView = { configuration in
            configuration.userContentController.addUserScript(TopNavigation.script)
            configuration.userContentController.add(TopNavigation.Messages(), name: TopNavigation.name)
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        // TB-6: every page but a tab's root hides the Tab Bar when pushed, as in Messages.
        Hotwire.config.defaultViewController = { url in
            let page = PageViewController(url: url)
            page.hidesBottomBarWhenPushed = AppRouter.shared.appTabs.root(of: url.path()) == nil
            return page
        }
        Hotwire.config.defaultNavigationController = { MainActor.assumeIsolated { TabNavigationController() } }
        Hotwire.registerRouteDecisionHandlers([LinkPolicyRouteHandler()])
        // Before any web view exists: their user agent names the components, which the page's controllers check.
        Hotwire.registerBridgeComponents([FormComponent.self, MenuComponent.self, ComposerComponent.self, JumpMenuComponent.self])
        // The bundled copy first, then the Command Center's own (spec path-configuration.md).
        Hotwire.loadPathConfiguration(from: [
            .file(Bundle.main.url(forResource: "path-configuration", withExtension: "json")!),
            .server(AppConfig.base.appending(path: "native/path_configuration/ios_v1.json")),
        ])
    }
}
