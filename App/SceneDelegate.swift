import CompanionKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        Self.configureHotwire()
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        // A tap on the Needs-you Card that launched the app (spec NC-6).
        if let link = connectionOptions.urlContexts.first?.url, let target = PushTarget(deepLink: link) {
            AppRouter.shared.open(target)
        }
        AppRouter.shared.attach(window)
        window.makeKeyAndVisible()
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        if let link = contexts.first?.url, let target = PushTarget(deepLink: link) {
            AppRouter.shared.open(target)
        }
    }

    private static func configureHotwire() {
        Hotwire.config.makeCustomWebView = { configuration in
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        Hotwire.config.defaultViewController = { PageViewController(url: $0) }
        Hotwire.registerRouteDecisionHandlers([LinkPolicyRouteHandler()])
        // Before any web view exists: their user agent names the components, which the page's controllers check.
        Hotwire.registerBridgeComponents([FormComponent.self, MenuComponent.self])
        // The bundled copy first, then the Command Center's own (spec path-configuration.md).
        Hotwire.loadPathConfiguration(from: [
            .file(Bundle.main.url(forResource: "path-configuration", withExtension: "json")!),
            .server(AppConfig.base.appending(path: "native/path_configuration/ios.json")),
        ])
    }
}
