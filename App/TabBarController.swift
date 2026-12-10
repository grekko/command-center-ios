import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// The Tab Bar (spec tab-bar.md, ADR 0009): Projects, Chats, Settings, one Navigator each. Tabs load when first
/// selected, so only Projects meets the Access login at launch.
@MainActor
final class TabBarController: HotwireTabBarController {
    /// When each tab was last left, for TB-11.
    private var leftAt: [TabArea: Date] = [:]
    private var hotwireTabs: [TabArea: HotwireTab] = [:]

    init(navigatorDelegate: NavigatorDelegate) {
        super.init(navigatorDelegate: navigatorDelegate, lazyLoadTabs: true)
    }

    func load() {
        let tabs = TabArea.allCases.map { area in
            HotwireTab(id: area.rawValue, title: area.title, image: UIImage(systemName: area.symbol),
                       url: area.startURL)
        }
        hotwireTabs = Dictionary(uniqueKeysWithValues: zip(TabArea.allCases, tabs))
        load(tabs)
    }

    var selectedArea: TabArea { selectedTab.flatMap { TabArea(rawValue: $0.identifier) } ?? .projects }

    func navigator(_ area: TabArea) -> Navigator? { hotwireTabs[area].flatMap { navigator(for: $0) } }

    func area(of navigator: Navigator) -> TabArea? { TabArea.allCases.first { self.navigator($0) === navigator } }

    /// An entry point from outside the app (TB-7): its tab, then the page pushed there (or a sheet by its rule).
    func show(_ url: URL) {
        let area = TabArea(path: url.path())
        if TabArea.root(of: url.path()) == area { return showRoot(area) }
        select(area)
        navigator(area)?.route(url)
    }

    /// A link to a tab's root (TB-3): that tab, back at its root, reloaded. A sheet over `source`'s tab closes first.
    func showRoot(_ area: TabArea, from source: Navigator? = nil) {
        if let source, source !== navigator(area) { source.rootViewController.dismiss(animated: true) }
        guard let navigator = navigator(area) else { return }
        let started = !navigator.rootViewController.viewControllers.isEmpty
        select(area)
        if started { navigator.clearAll(animated: true) }
    }

    private func select(_ area: TabArea) {
        if area != selectedArea {
            willSwitch(to: area)
            selectedTab = tabs.first { $0.identifier == area.rawValue }
        }
        navigator(area)?.start() // only loads a tab that never did
    }

    /// TB-11: a tab left half a minute ago or longer reloads its visible page as it comes back.
    private func willSwitch(to area: TabArea) {
        let now = Date()
        leftAt[selectedArea] = now
        if let left = leftAt[area], now.timeIntervalSince(left) >= AppReturn.refreshAfter, let navigator = navigator(area) {
            AppRouter.shared.refreshVisiblePage(of: navigator)
        }
    }

    // MARK: UITabBarControllerDelegate

    /// TB-4: the selected tab tapped again pops to its root, and at its root scrolls to the top.
    @objc(tabBarController:shouldSelectTab:)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard let area = TabArea(rawValue: tab.identifier), let navigator = navigator(area) else { return true }
        guard area == selectedArea else {
            willSwitch(to: area)
            return true
        }
        let stack = navigator.rootViewController
        if stack.viewControllers.count > 1 {
            stack.popToRootViewController(animated: true)
        } else {
            let scrollView = navigator.session.webView.scrollView
            scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: true)
        }
        return false
    }
}

extension TabArea {
    var title: String {
        switch self {
        case .projects: String(localized: "tab.projects", defaultValue: "Projects")
        case .chats: String(localized: "tab.chats", defaultValue: "Chats")
        case .settings: String(localized: "tab.settings", defaultValue: "Settings")
        }
    }

    /// Projects starts at the bare base URL, as the single Navigator did: `/` matches the `clear_all` rule, which
    /// shows nothing on an empty stack.
    var startURL: URL {
        self == .projects ? AppConfig.base : URL(string: rootPath, relativeTo: AppConfig.base)!.absoluteURL
    }

    var symbol: String {
        switch self {
        case .projects: "folder"
        case .chats: "bubble.left.and.bubble.right"
        case .settings: "gearshape"
        }
    }
}
