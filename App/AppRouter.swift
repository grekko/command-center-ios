import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// Owns the window's root: the Hotwire Navigator once signed in, the Access login before.
/// Targets from App Pushes and the Needs-you Card that arrive before the Navigator is ready
/// (cold launch, login in front) wait and open once it is (spec AP-8).
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var navigator: Navigator?
    private var pending: PushTarget?
    private var submitting: Visitable?
    /// FormComponent's success haptic, waiting for the redirect that closed its sheet: on a redirect out of a sheet,
    /// Hotwire dismisses the sheet first and routes the redirect after (Navigator.session(_:didProposeVisit:)).
    var onSheetAnswer: ((URL) -> Void)?

    func attach(_ window: UIWindow) {
        self.window = window
        startNavigator()
    }

    func open(_ target: PushTarget) {
        if case .external(let url) = target {
            UIApplication.shared.open(url)
        }
        guard let navigator else {
            pending = target
            return
        }
        navigator.route(target.url(base: AppConfig.base))
    }

    func route(_ url: URL) {
        navigator?.route(url)
    }

    /// The Access login took over (cold boot, or a session expired mid-use).
    func showLogin(_ url: URL) {
        guard !(window?.rootViewController is AccessLoginViewController) else { return }
        navigator = nil
        window?.rootViewController = AccessLoginViewController(url: url) { [weak self] landed in
            self?.startNavigator(landedAt: landed)
        }
    }

    private func startNavigator(landedAt landed: URL? = nil) {
        let navigator = Navigator(configuration: .init(name: "main", startLocation: AppConfig.base), delegate: self)
        self.navigator = navigator
        window?.rootViewController = navigator.rootViewController
        navigator.start()
        // `pending` stays until a page has loaded signed in: if Access takes over first, the next Navigator opens it.
        let target = pending.map { $0.url(base: AppConfig.base) } ?? landed
        if let target, target.path() != "/" { navigator.route(target) }
    }

    /// Back after half a minute away (spec SB-22): the visible page reloads in place, which Turbo morphs, under its
    /// own screenshot as in SB-13. Not while a sheet is open, which may hold a typed draft, nor mid-submit.
    func refreshVisiblePage() {
        guard let navigator, submitting == nil, navigator.rootViewController.presentedViewController == nil,
              let page = navigator.rootViewController.topViewController as? Visitable else { return }
        page.visitableView.updateScreenshot()
        navigator.session.visit(page, action: .replace)
    }

    // MARK: NavigatorDelegate

    /// A form in a sheet (a Popover's, ＋ Task's) redirects to /, whose clear_all dismisses the sheet and refreshes the page behind with a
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
        if [.clearAll, .refresh].contains(proposal.presentation) {
            (navigator.rootViewController.topViewController as? Visitable)?.visitableView.updateScreenshot()
        }
        guard proposal.context == .modal else { return .accept }
        let controller = Hotwire.config.defaultViewController(proposal.url)
        controller.additionalSafeAreaInsets.top = 16
        return .acceptCustom(controller)
    }

    func requestDidFinish(at url: URL) {
        guard AppConfig.destination(of: url) == .app else { return }
        if let pending, url == pending.url(base: AppConfig.base) || pending == .dashboard { self.pending = nil }
        Registrar.shared.signedInPageLoaded()
    }

    /// Turbo's progress bar is the browser adapter's; under Hotwire Native a slow submit (＋ Task starts a Worker
    /// before it answers, seconds) showed nothing but a faded button. The spinner is native (spec SB-12).
    func formSubmissionDidStart(to url: URL) {
        submitting = navigator?.activeNavigationController.topViewController as? Visitable
        submitting?.showVisitableActivityIndicator()
    }

    func formSubmissionDidFinish(at url: URL) {
        submitting?.hideVisitableActivityIndicator()
        submitting = nil
    }

    func visitableDidFailRequest(_ visitable: Visitable, error: HotwireNativeError, retryHandler: RetryBlock?) {
        ConnectionErrorView.present(on: visitable.visitableViewController, retry: retryHandler)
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
            if ["https", "http", "mailto", "tel"].contains(url.scheme ?? "") {
                MainActor.assumeIsolated { _ = UIApplication.shared.open(url) }
            }
        }
        return .cancel
    }
}
