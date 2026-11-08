@preconcurrency import HotwireNative
import UIKit
import WebKit

/// Hotwire's web view controller, titled by the page it shows (spec SB-18). Hotwire 1.3.1 copies
/// `webView.title` once, in `visitableDidRender`; a sheet's web view can still hold the previous page's
/// title then (a Proposal sheet titled "Work History"). Following the title while this controller holds
/// the web view picks up the page's own title as soon as WebKit reports it.
final class PageViewController: HotwireWebViewController {
    private var titleObservation: NSKeyValueObservation?

    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
        titleObservation = webView.observe(\.title, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard let self, let title = webView.title, !title.isEmpty else { return }
                log.debug("page title: \(title, privacy: .public) (was \(self.navigationItem.title ?? "nil", privacy: .public))")
                self.navigationItem.title = title
            }
        }
    }

    /// A sheet's first page is a cold boot, and Hotwire 1.3.1 follows its server redirect without proposing it
    /// (`ColdBootVisit.swift:95`): a Proposal decided before its push was tapped redirected `/popovers/<id>` to `/`,
    /// and the dashboard showed inside the sheet. Route where the sheet landed, as Hotwire does for a warm sheet's
    /// redirect (its web view still shows the requested URL here, Turbo proposes the redirect itself), (spec SB-19).
    override func visitableDidRender() {
        super.visitableDidRender()
        guard let landed = visitableView.webView?.url, landed != initialVisitableURL,
              Hotwire.config.pathConfiguration.properties(for: initialVisitableURL).context == .modal,
              Hotwire.config.pathConfiguration.properties(for: landed).context != .modal else { return }
        log.info("sheet redirected to \(landed.absoluteString, privacy: .public), routing it")
        AppRouter.shared.route(landed)
    }

    /// Pushed pages share one web view: stop before the next page's title would rename this one.
    override func visitableWillDeactivateWebView() {
        titleObservation = nil
        super.visitableWillDeactivateWebView()
    }
}
