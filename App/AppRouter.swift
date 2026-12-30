import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// Owns the window's root: the Tab Bar once signed in, the Access login before (ADR 0009).
/// Targets from App Pushes and the Needs-you Card open in their own tab (TB-7); each also waits until a page has
/// loaded, so one that meets the Access login (cold launch, expired session) opens after it (spec AP-8).
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var tabBar: TabBarController?
    private var pending: PushTarget?
    private var submitting: Visitable?
    private var preloader = TabPreloader()
    /// FormComponent's success haptic, waiting for the redirect that closed its sheet: on a redirect out of a sheet,
    /// Hotwire dismisses the sheet first and routes the redirect after (Navigator.session(_:didProposeVisit:)).
    var onSheetAnswer: ((URL) -> Void)?

    func attach(_ window: UIWindow) {
        self.window = window
        startTabBar()
    }

    /// The Tab Bar's tabs.
    var appTabs: [AppTab] { tabBar?.appTabs ?? AppTab.initial }

    /// The name of the tab whose first page `controller` is, else nil (TB-22).
    func tabTitle(ofRoot controller: UIViewController) -> String? { tabBar?.tabTitle(ofRoot: controller) }

    func open(_ target: PushTarget) {
        if case .external(let url) = target {
            UIApplication.shared.open(url)
        }
        // Also with a Tab Bar up: at a cold launch the tap arrives after `attach`, before Access has taken over.
        pending = target
        tabBar?.show(target.url(base: AppConfig.base))
    }

    func route(_ url: URL) {
        tabBar?.activeNavigator.route(url)
    }

    /// The Access login took over (cold boot, or a session expired mid-use).
    func showLogin(_ url: URL) {
        guard !(window?.rootViewController is AccessLoginViewController) else { return }
        tabBar = nil
        window?.rootViewController = AccessLoginViewController(url: url) { [weak self] landed in
            self?.startTabBar(landedAt: landed)
        }
    }

    private func startTabBar(landedAt landed: URL? = nil) {
        preloader = TabPreloader()
        let tabBar = TabBarController(AppTab.stored(in: .standard), navigatorDelegate: self)
        self.tabBar = tabBar
        window?.rootViewController = tabBar
        // `pending` stays until a page has loaded signed in: if Access takes over first, the next Tab Bar opens it.
        if let target = PushTarget.routeAfterStart(pending: pending, landed: landed, base: AppConfig.base,
                                                   tabs: tabBar.appTabs) { tabBar.show(target) }
        tabBar.startSelected()  // the start tab, unless the target already gave its tab a page
    }

    /// The page's top navigation (TB-19): another list rebuilds the Tab Bar and is stored.
    func tabsArrived(_ body: Any) {
        if let on = LowQuota.isOn(message: body) { lowQuota = on }
        guard let tabBar, let tabs = AppTab.list(message: body, base: AppConfig.base), tabs != tabBar.appTabs else { return }
        AppTab.store(tabs, in: .standard)
        tabBar.update(tabs)
        tabBar.startSelected()
        preloadNext()
    }

    /// TB-21: the Command Center's Low Quota Mode as the latest page render told it; every page's bar follows it. Not stored: a
    /// label from yesterday would claim a mode that may be over.
    private(set) var lowQuota = false {
        didSet { if lowQuota != oldValue { NotificationCenter.default.post(name: .lowQuotaChanged, object: nil) } }
    }

    /// TB-20: the next unloaded tab loads in the background.
    private func preloadNext() {
        guard let tabBar, let path = preloader.next(tabs: tabBar.appTabs, selected: tabBar.selectedPath,
                                                    loaded: tabBar.loadedPaths) else { return }
        log.info("Preloading tab \(path, privacy: .public)")
        tabBar.preload(path)
    }

    /// Back after half a minute away (spec SB-22): the visible page reloads in place, which Turbo morphs, under its
    /// own screenshot as in SB-13. Not while a sheet is open, which may hold a typed draft, nor mid-submit.
    /// TB-11: the selected tab's, or `navigator`'s as its tab comes back.
    func refreshVisiblePage(of navigator: Navigator? = nil) {
        guard let navigator = navigator ?? tabBar?.activeNavigator, submitting == nil, navigator.rootViewController.presentedViewController == nil,
              let page = navigator.rootViewController.topViewController as? Visitable else { return }
        page.visitableView.updateScreenshot()
        navigator.session.visit(page, action: .replace)
    }

    // MARK: NavigatorDelegate

    /// A form in a sheet (a Popover's, ＋ Change Request's) redirects to /, whose clear_all dismisses the sheet and refreshes the page behind with a
    /// `replace` visit, which Turbo morphs. Hotwire covers the web view with the page's screenshot while that visit
    /// starts, but only takes the screenshot when the page is left, and a sheet doesn't leave it: the screenshot was
    /// empty, so the page went white until the morph. Take it now, so the cover shows the page as it is (spec SB-13).
    ///
    /// The Command Center pads its pages by `max(1rem, env(safe-area-inset-top))`: under a sheet's bar that is
    /// exactly the bar, so a sheet's first line touched it. 16 pt more safe area gives the sheet the 1rem gap
    /// its sides have (spec SB-17). The dashboard's own header brings its gap, so pushed pages stay as they are.
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        if let onSheetAnswer {
            self.onSheetAnswer = nil
            onSheetAnswer(proposal.url)
        }
        HomeScreenActions.noteVisit(proposal.url)
        // TB-3: a link to a tab's root shows what it names there. With a query, in its own tab at its root, it replaces the
        // page in place; `showRoot`'s own visit passes.
        if let tabBar, let from = tabBar.path(of: navigator), !tabBar.takeRootVisit(proposal.url) {
            let tabs = tabBar.appTabs, path = proposal.url.path(), hasQuery = proposal.url.query() != nil
            let depth = navigator.rootViewController.viewControllers.count
            if tabs.isInPageSwitch(path: path, hasQuery: hasQuery, from: from, stackDepth: depth) {
                if proposal.options.action == .advance {
                    navigator.route(proposal.url, options: VisitOptions(action: .replace))
                    return .reject
                }
            } else if let tab = tabs.switchTarget(path: path, hasQuery: hasQuery, clearAll: proposal.presentation == .clearAll,
                                                  from: from, stackDepth: depth) {
                tabBar.showRoot(tab, link: proposal.url, from: navigator)
                return .reject
            }
        }
        if [.clearAll, .refresh].contains(proposal.presentation) {
            (navigator.rootViewController.topViewController as? Visitable)?.visitableView.updateScreenshot()
        }
        guard proposal.context == .modal else { return .accept }
        let controller = Hotwire.config.defaultViewController(proposal.url)
        controller.additionalSafeAreaInsets.top = 16
        return .acceptCustom(controller)
    }

    /// A page rendered in a Hotwire web view (`PageViewController`): the only sign of a signed-in load (SB-7). Hotwire's
    /// `requestDidFinish` also fires for a visit that was cancelled or failed (a cold boot redirected to Access, or one a
    /// deep link's route cancels) with a Command Center URL, so it asked for notifications before sign-in.
    func pageDidRender(at url: URL, from controller: UIViewController) {
        log.info("Page rendered: \(url.absoluteString, privacy: .public)")
        targetSettled()
        Registrar.shared.signedInPageLoaded()
        preloader.pageRendered(in: tabBar?.path(of: controller))
        preloadNext()
    }

    /// AP-8: `open` or `startTabBar` routed the waiting target. Once a page of this Tab Bar renders or fails (404, 5xx, offline), the
    /// session is signed in and the target was tried: a later sign-in must not reopen it. Only an Access takeover before
    /// either (`showLogin` first sets `tabBar` to nil) keeps it for the next Tab Bar. A target whose visit was cancelled
    /// (a sheet's redirect, SB-19) goes too, with the render of the page the redirect routed to.
    private func targetSettled() {
        if tabBar != nil { pending = nil }
    }

    /// Turbo's progress bar is the browser adapter's; under Hotwire Native a slow submit (＋ Change Request starts a Worker
    /// before it answers, seconds) showed nothing but a faded button. The spinner is native (spec SB-12).
    func formSubmissionDidStart(to url: URL) {
        submitting = tabBar?.activeNavigator.activeNavigationController.topViewController as? Visitable
        submitting?.showVisitableActivityIndicator()
    }

    func formSubmissionDidFinish(at url: URL) {
        submitting?.hideVisitableActivityIndicator()
        submitting = nil
    }

    func visitableDidFailRequest(_ visitable: Visitable, error: HotwireNativeError, retryHandler: RetryBlock?) {
        log.info("Page failed (status \(error.statusCode.map(String.init) ?? "none", privacy: .public)): \(error.localizedDescription, privacy: .public)")
        targetSettled()
        let failed = tabBar?.path(of: visitable.visitableViewController)
        preloader.visitFailed(in: failed)
        (visitable as? PageViewController)?.loadedURL = nil
        ConnectionErrorView.present(on: visitable.visitableViewController, failure: PageFailure(status: error.statusCode), retry: retryHandler.map { retry in
            { [weak self] in
                self?.preloader.visitStarted(in: failed)  // no preload next to the retry
                retry()
            }
        })
        preloadNext()
    }
}

/// Decides every route with CompanionKit's LinkPolicy (spec SB-5). Replaces Hotwire's default handlers:
/// the Access login would otherwise open in SFSafariViewController, which doesn't share the app's cookies.
struct LinkPolicyRouteHandler: RouteDecisionHandler {
    let name = "link-policy"

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool { true }

    func handle(proposal: VisitProposal, configuration: Navigator.Configuration, navigator: Navigating) -> Router.Decision {
        let url = proposal.url
        switch AppConfig.destination(of: url) {
        case .app:
            return .navigate
        case .accessLogin:
            MainActor.assumeIsolated { AppRouter.shared.showLogin(url) }
        case .external:
            if LinkPolicy.opensOutside(url) {
                MainActor.assumeIsolated { UIApplication.shared.open(url) }
            }
        }
        return .cancel
    }
}

extension Notification.Name {
    static let lowQuotaChanged = Notification.Name("lowQuotaChanged")
    /// The server's page at `userInfo["url"]` loaded in the web view that is the notification's object (TopNavigation's message).
    static let pageDidLoad = Notification.Name("pageDidLoad")
}
