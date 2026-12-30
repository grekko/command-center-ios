import CompanionKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// The Tab Bar (spec tab-bar.md, ADR 0009, ADR 0010): one tab per link of the Command Center's top navigation, each
/// with its own Navigator. Only the selected tab loads at launch, so a cold start meets the Access login once; the
/// others preload after it (`TabPreloader`). Not Hotwire's `HotwireTabBarController`: it fixes its tabs at creation.
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    private(set) var appTabs: [AppTab] = []  // `tabs` is UIKit's
    private(set) var navigators: [String: Navigator] = [:]  // by the tab's path
    /// When each tab was last left or preloaded, for TB-11.
    private var leftAt: [String: Date] = [:]
    private unowned let navigatorDelegate: NavigatorDelegate

    init(_ appTabs: [AppTab], navigatorDelegate: NavigatorDelegate) {
        self.navigatorDelegate = navigatorDelegate
        super.init(nibName: nil, bundle: nil)
        mode = .tabBar  // no sidebar on iPad
        update(appTabs)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `read` is the page's top navigation (TB-19). A path that stays keeps its tab, Navigator and page, and stays
    /// selected if it was; when the selected one is gone (and at launch) the start tab, Needs you, is selected. The caller starts the selected tab.
    /// ponytail: at most five tabs fit the iPhone before iOS's "More" list, which doesn't show a Navigator's page;
    /// handle more when the web gets a sixth link.
    func update(_ read: [AppTab]) {
        let selected = selectedTab?.identifier
        // UIKit reports a selection while the tabs change: that must not start a tab before the router has routed.
        delegate = nil
        defer { delegate = self }
        appTabs = read
        navigators = Dictionary(uniqueKeysWithValues: read.map { ($0.path, navigators[$0.path] ?? makeNavigator($0)) })
        // Workaround for an iOS bug (27.3, iPhone Duo's side bar): a shown bar keeps the kept tabs' old places, so two tabs
        // are drawn on top of each other until a tap. `setTabs(_:animated:)` and `performBatchUpdates` do the same; a bar
        // hidden during the change is laid out anew. Nothing is drawn in between, so it doesn't flicker.
        // Only where the bar stands upright (the Duo's side bar): on an iPhone's bottom bar, hiding it moved a page scrolled
        // to its end 49 points down in Depot iOS and Steuern iOS (not reproduced here). Check 20a.
        let sideBar = tabBar.bounds.height > tabBar.bounds.width
        isTabBarHidden = sideBar
        defer { isTabBarHidden = false }
        tabs = read.map { tab in
            let navigator = navigators[tab.path]!
            let item = tabs.first { $0.identifier == tab.path }
                ?? UITab(title: tab.title, image: UIImage(systemName: tab.symbol), identifier: tab.path) { _ in
                    navigator.rootViewController
                }
            item.title = tab.title
            return item
        }
        // A renamed tab's first page follows its name now (TB-22).
        for navigator in navigators.values { (navigator.rootViewController.viewControllers.first as? PageViewController)?.updateBarTitle() }
        selectedTab = tabs.first { $0.identifier == selected } ?? tab(forIdentifier: read.startTab?.path ?? "") ?? tabs.first
    }

    private func makeNavigator(_ tab: AppTab) -> Navigator {
        let navigator = Navigator(configuration: .init(name: tab.path, startLocation: tab.url(base: AppConfig.base)),
                                  delegate: navigatorDelegate)
        (navigator.rootViewController as? TabNavigationController)?.modal = navigator.modalRootViewController
        return navigator
    }

    var selectedPath: String { selectedTab?.identifier ?? appTabs.startTab!.path }

    var activeNavigator: Navigator { navigators[selectedPath]! }

    /// The path of the tab `navigator` belongs to.
    func path(of navigator: Navigator) -> String? {
        navigators.first { $0.value === navigator }?.key
    }

    /// The path of the tab whose navigation stack holds `controller`; nil for a sheet's page.
    func path(of controller: UIViewController) -> String? {
        navigators.first { $0.value.rootViewController.viewControllers.contains(controller) }?.key
    }

    /// The name of the tab whose first page `controller` is (TB-22); nil for any other page, and for a sheet's.
    func tabTitle(ofRoot controller: UIViewController) -> String? {
        guard let path = path(of: controller), navigators[path]?.rootViewController.viewControllers.first === controller else { return nil }
        return appTabs.first { $0.path == path }?.title
    }

    /// Tabs that already have a page (shown, routed or preloading).
    var loadedPaths: Set<String> {
        Set(navigators.filter { !$0.value.rootViewController.viewControllers.isEmpty }.keys)
    }

    /// An entry point from outside the app (TB-7): its tab, then the page pushed there (or a sheet by its rule).
    func show(_ url: URL) {
        // A sheet open in any tab closes first. The target's stack can't do that: it closes only its own modal.
        guard presentedViewController == nil else {
            return dismiss(animated: false) { [weak self] in self?.show(url) }
        }
        let tab = appTabs.home(for: url.path())
        if appTabs.root(of: url.path()) != nil { return showRoot(tab, link: url) }
        select(tab.path)
        navigators[tab.path]?.route(url)
    }

    /// The URL `showRoot` is routing; `takeRootVisit` lets that one visit pass the TB-3 check.
    private var rootVisit: URL?

    func takeRootVisit(_ url: URL) -> Bool {
        defer { rootVisit = nil }
        return rootVisit == url
    }

    /// A link to a tab's root (TB-3): that tab, back at its root, showing what the link names: its query view, else the
    /// tab's start page. A sheet over `source`'s tab closes first.
    func showRoot(_ tab: AppTab, link: URL, from source: Navigator? = nil) {
        guard let navigator = navigators[tab.path] else { return }
        if let source, source !== navigator { source.rootViewController.dismiss(animated: true) }
        let url = tab.rootURL(for: link, base: AppConfig.base)
        let root = navigator.rootViewController
        guard let shown = (root.viewControllers.first as? Visitable)?.initialVisitableURL else {
            // Not started yet: it starts at the link's URL, one load.
            rootVisit = url
            navigator.route(url)
            return select(tab.path)
        }
        select(tab.path)
        if shown == url { return navigator.clearAll(animated: true) }  // the root already shows it: pop and refresh
        // Without animation: an animated pop still running when the replace lands left the popped page's content as the root.
        root.dismiss(animated: false)
        root.popToRootViewController(animated: false)
        rootVisit = url
        navigator.route(url, options: VisitOptions(action: .replace))
    }

    /// Starts the tab with its root page if it has none yet.
    private func start(_ path: String) {
        guard let navigator = navigators[path], navigator.rootViewController.viewControllers.isEmpty else { return }
        navigator.start()
    }

    func startSelected() {
        start(selectedPath)
    }

    /// In the background. It counts as shown now, so TB-11 reloads it when they open it half a minute later or more.
    func preload(_ path: String) {
        leftAt[path] = Date()
        start(path)
    }

    private func select(_ path: String) {
        if path != selectedPath {
            willSwitch(to: path)
            selectedTab = tab(forIdentifier: path)
        }
        start(path)
    }

    /// TB-11: a tab left half a minute ago or longer reloads its visible page as it comes back.
    private func willSwitch(to path: String) {
        let now = Date()
        leftAt[selectedPath] = now
        if let left = leftAt[path], now.timeIntervalSince(left) >= AppReturn.refreshAfter, let navigator = navigators[path] {
            AppRouter.shared.refreshVisiblePage(of: navigator)
        }
    }

    // MARK: UITabBarControllerDelegate

    /// TB-4: the selected tab tapped again pops a pushed page to the tab's root (UIKit's own behaviour for a tab re-tap;
    /// the iPad's top Tab Bar stays over pushed pages, TB-6), else scrolls the root to the top.
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard let navigator = navigators[tab.identifier] else { return true }
        guard tab.identifier == selectedPath else {
            willSwitch(to: tab.identifier)
            return true
        }
        if navigator.rootViewController.viewControllers.count > 1 {
            navigator.rootViewController.popToRootViewController(animated: true)
            return false
        }
        let scrollView = navigator.session.webView.scrollView
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: true)
        return false
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        startSelected()
    }
}

/// Every Navigator's stack. Hotwire calls `dismiss` on a stack at every visit to close the modal it may have presented;
/// UIKit hands that to whoever presents, so a tab preloading in the background would close the sheet the selected tab
/// has open (ADR 0010). So a main stack closes only its own modal.
final class TabNavigationController: HotwireNavigationController {
    /// The Navigator's modal stack (`modalRootViewController`); nil on a modal stack, which dismisses as ever (UIKit
    /// sends it the dismissal of an alert or menu over a sheet).
    weak var modal: UIViewController?

    /// ADR 0011: Hotwire's `medium` sheet (`modal_style`) has a medium and a large detent, which a regular-width iPad
    /// docks at the bottom. With the large detent alone it is the centred page sheet of every other sheet.
    override func present(_ viewController: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        if UIDevice.current.userInterfaceIdiom == .pad { viewController.sheetPresentationController?.detents = [.large()] }
        super.present(viewController, animated: flag, completion: completion)
    }

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        if let modal, presentedViewController !== modal {
            completion?()
            return
        }
        super.dismiss(animated: flag, completion: completion)
    }
}

/// Posts the Command Center's top navigation links, the tabs (TB-19), and its `data-low-quota` (TB-21) after every Turbo
/// render: `turbo:load` (a visit) and `turbo:morph` (a same-page refresh). `textContent`, since the web hides `nav.main`
/// in the app. `lowQuota` is "" without the attribute and null without `nav.main` or on a restoration visit (Back).
/// `loaded` is the page's address once a visit completed (`turbo:load`; a cached preview and a failed visit send none), null
/// for a visit without a request, Back from Turbo's cache: that page's error screen goes then (`.pageDidLoad`, spec SB-9a).
@MainActor
enum TopNavigation {
    static let name = "topNavigation"

    static let script = WKUserScript(source: """
        (() => {
          let action  // the latest visit's: a "restore" renders Turbo's cached snapshot, whose data-low-quota may be stale
          const post = loaded => {
            const nav = document.querySelector("nav.main")
            window.webkit.messageHandlers.\(name).postMessage({
              tabs: [...document.querySelectorAll("nav.main > a")].map(a => ({ title: a.textContent, href: a.href })),
              lowQuota: action == "restore" ? null : nav && (nav.dataset.lowQuota ?? ""),
              loaded
            })
          }
          document.addEventListener("turbo:visit", event => action = event.detail.action)
          document.addEventListener("turbo:load", () => {
            const visit = window.Turbo?.navigator.currentVisit  // none on a cold boot
            post(visit && !visit.response ? null : location.href)
          })
          document.addEventListener("turbo:morph", () => { action = null; post(null) })
        })()
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)

    final class Messages: NSObject, WKScriptMessageHandler {
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame else { return }
            MainActor.assumeIsolated {
                AppRouter.shared.tabsArrived(message.body)
                guard let url = LoadedPage.url(message: message.body) else { return }
                NotificationCenter.default.post(name: .pageDidLoad, object: message.webView, userInfo: ["url": url])
            }
        }
    }
}
