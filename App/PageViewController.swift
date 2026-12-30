import CompanionKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// Hotwire's web view controller, titled by the page it shows, except a tab's first page (spec SB-18, TB-22). Hotwire 1.3.1 copies
/// `webView.title` once, in `visitableDidRender`; a sheet's web view can still hold the previous page's
/// title then (a Proposal sheet titled "Change Requests · Command Center iOS"). Following the title while this controller holds
/// the web view picks up the page's own title as soon as WebKit reports it.
final class PageViewController: HotwireWebViewController {
    private var titleObservation: NSKeyValueObservation?
    private var urlObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?
    private var loadObserver: NSObjectProtocol?
    /// What the web view last loaded while this controller held it, since the last failure; not always this page (`removeErrorIfLoaded`).
    var loadedURL: URL?

    /// On iPad the top Tab Bar takes the bar's centre, so the title goes to the leading edge (ADR 0011).
    override init(url: URL) {
        super.init(url: url)
        if UIDevice.current.userInterfaceIdiom == .pad { navigationItem.style = .editor }
        showLowQuota()
        NotificationCenter.default.addObserver(self, selector: #selector(showLowQuota), name: .lowQuotaChanged, object: nil)
    }

    private lazy var lowQuotaItem: UIBarButtonItem = {
        let item = UIBarButtonItem(customView: makeLowQuotaLabel())
        item.hidesSharedBackground = true  // glass behind it would turn its amber to a mask
        return item
    }()

    /// TB-21: the "Low quota" capsule, a non-interactive bar item, while Low Quota Mode is on. iPhone: left, beside the
    /// Back button. iPad: the Back button, capsule and leading title (ADR 0011) don't all fit left of the centred top
    /// Tab Bar, so it goes right, inside the Jump Menu's and a form's Save. Those two replace the right items, so they
    /// call this again after they do.
    @objc func showLowQuota() {
        let on = AppRouter.shared.lowQuota
        if UIDevice.current.userInterfaceIdiom == .pad {
            let others = (navigationItem.rightBarButtonItems ?? []).filter { $0 !== lowQuotaItem }
            navigationItem.rightBarButtonItems = on ? others + [lowQuotaItem] : others
        } else {
            navigationItem.leftBarButtonItem = on ? lowQuotaItem : nil
            navigationItem.leftItemsSupplementBackButton = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Back to a page whose `<head>` tracks other elements (from the Map, or after a deploy) makes Turbo invalidate the
    /// page. Hotwire 1.3.1 then reloads its topmost visitable, which is still the page just left while the pop animates: an
    /// answer faster than the animation left this one under a spinner for good (spec SB-36). Once it has appeared, load it.
    /// Hotwire's reload of the page just left still happens once before this one: check both when upgrading Hotwire.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let session = visitableDelegate as? Session, let topmost = session.topmostVisitable, topmost !== self else { return }
        log.info("page invalidated during the pop, reloading \(self.initialVisitableURL.absoluteString, privacy: .public)")
        session.visit(self, reload: true)
        session.visitableViewDidAppear(self)  // completes the visit: this is the topmost visitable now
    }

    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
        loadObserver = NotificationCenter.default.addObserver(forName: .pageDidLoad, object: webView, queue: .main) { [weak self] note in
            let url = note.userInfo?["url"] as? URL
            MainActor.assumeIsolated {
                self?.loadedURL = url
                self?.removeErrorIfLoaded()
            }
        }
        titleObservation = webView.observe(\.title, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated { self?.updateBarTitle() }
        }
        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated { self?.leaveSheetIfRedirected(to: webView.url) }
        }
        // A whole new document (a cold boot: pull to refresh, a retry), not a Turbo visit or morph (spec NV-26).
        loadingObservation = webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard webView.isLoading, let self, let jumpMenu: JumpMenuComponent = self.bridgeDelegate.component() else { return }
                jumpMenu.pageWillLoad()
            }
        }
    }

    /// TB-22: a tab's first page shows the tab's name, every other page and sheet its own title. Never called as the web
    /// view activates: the shared web view still holds the previous page's title until this page's own arrives.
    func updateBarTitle() {
        let title = AppTab.barTitle(tabTitle: AppRouter.shared.tabTitle(ofRoot: self),
                                    pageTitle: visitableView.webView?.title, current: navigationItem.title)
        guard navigationItem.title != title else { return }
        log.debug("bar title: \(title ?? "nil", privacy: .public) (was \(self.navigationItem.title ?? "nil", privacy: .public))")
        navigationItem.title = title
    }

    /// A tab's first page shows its name from the start, while it loads or fails; any other page has no title until its own renders.
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if AppRouter.shared.tabTitle(ofRoot: self) != nil { updateBarTitle() }
    }

    /// A sheet's first page is a cold boot, and Hotwire 1.3.1 follows its server redirect without proposing it
    /// (`ColdBootVisit.swift:95`): a Proposal decided before its push was tapped redirected `/popovers/<id>` to `/`,
    /// and the dashboard showed inside the sheet; to turbo-rails' `/recede_historical_location`, a page without
    /// Turbo, and the sheet ended in "Can't reach". Route where the redirect points as soon as WebKit follows it, as
    /// Hotwire does for a warm sheet, whose web view keeps the requested URL while Turbo proposes the redirect (SB-19).
    private func leaveSheetIfRedirected(to landed: URL?) {
        guard let landed, landed != initialVisitableURL,
              Hotwire.config.pathConfiguration.properties(for: initialVisitableURL).context == .modal,
              Hotwire.config.pathConfiguration.properties(for: landed).context != .modal else { return }
        urlObservation = nil
        log.info("sheet redirected to \(landed.absoluteString, privacy: .public), routing it")
        AppRouter.shared.route(landed)
    }

    /// SB-9a: the error goes once this page itself has loaded. After a failed cold boot the document before it still runs in
    /// the web view, maybe another page's, and reloads itself, so the address decides. Hotwire has hidden the web view then,
    /// and no visit of its own shows it again.
    private func removeErrorIfLoaded() {
        guard ConnectionErrorView.isShown(on: self), let loadedURL, LoadedPage.isSame(loadedURL, currentVisitableURL) else { return }
        ConnectionErrorView.remove(from: self)
        visitableView.hideScreenshot()
    }

    /// Hotwire also reports the render of Turbo's cached preview, up to about 90 ms later and possibly after the visit failed:
    /// a render alone doesn't remove the error. It does settle `currentVisitableURL` after a redirect, so look again.
    override func visitableDidRender() {
        super.visitableDidRender()
        removeErrorIfLoaded()
        updateBarTitle()  // Hotwire has just copied `webView.title` over it
        AppRouter.shared.pageDidRender(at: initialVisitableURL, from: self)
    }

    /// Pushed pages share one web view: stop before the next page's title would rename this one.
    override func visitableWillDeactivateWebView() {
        titleObservation = nil
        urlObservation = nil
        loadingObservation = nil
        loadObserver.map(NotificationCenter.default.removeObserver)
        loadObserver = nil
        super.visitableWillDeactivateWebView()
    }
}
