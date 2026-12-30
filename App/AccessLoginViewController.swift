import CompanionKit
import UIKit
import WebKit

/// The Cloudflare Access login (email one-time PIN) in a plain web view on the default data store,
/// so the cookie it sets is the one the Hotwire web views and native requests use (spec SB-1, ADR 0002).
/// Done when a page of the Command Center itself finishes loading.
final class AccessLoginViewController: UIViewController, WKNavigationDelegate {
    private let url: URL
    private let done: (URL) -> Void
    private lazy var webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

    init(url: URL, done: @escaping (URL) -> Void) {
        self.url = url
        self.done = done
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        webView.navigationDelegate = self
        #if DEBUG
        webView.isInspectable = true
        #endif
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = action.request.url, action.targetFrame?.isMainFrame ?? false else { return .allow }
        if AppConfig.destination(of: target) == .external {
            if LinkPolicy.opensOutside(target) { await UIApplication.shared.open(target) }
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let landed = webView.url, AppConfig.destination(of: landed) == .app else { return }
        log.info("Access login done at \(landed.path(), privacy: .public)")
        done(landed)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        ConnectionErrorView.present(on: self, failure: .unreachable(status: nil)) { [weak self] in
            guard let self else { return }
            webView.load(URLRequest(url: url))
        }
    }
}
