import CompanionKit
import SwiftUI
import UIKit

/// Shown when a page can't load (spec SB-9), with the approved copy instead of Hotwire's default.
struct ConnectionErrorView: View {
    let failure: PageFailure
    let retry: () -> Void

    private var copy: (title: String, body: String, symbol: String) {
        switch failure {
        case .gone:
            (String(localized: "error.gone.title", defaultValue: "This page is gone"),
             String(localized: "error.gone.body", defaultValue: "What it showed has ended or was removed."),
             "questionmark.folder")
        case .serverError(let status):
            (String(localized: "error.server.title", defaultValue: "The Command Center had an error"),
             String(localized: "error.server.body", defaultValue: "It answered with error \(status). Try again in a moment."),
             "exclamationmark.triangle")
        case .unreachable(let status):
            (String(localized: "error.offline.title", defaultValue: "Can't reach the Command Center"),
             status == nil
                ? String(localized: "error.offline.body", defaultValue: "Check your connection, then try again.")
                : String(localized: "error.down.body", defaultValue: "Your connection works, but the Command Center doesn't answer."),
             "wifi.exclamationmark")
        }
    }

    var body: some View {
        ContentUnavailableView {
            Label(copy.title, systemImage: copy.symbol)
        } description: {
            Text(copy.body)
        } actions: {
            Button(String(localized: "error.retry", defaultValue: "Try again"), action: retry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    @MainActor
    static func isShown(on controller: UIViewController) -> Bool {
        controller.children.contains { $0 is UIHostingController<ConnectionErrorView> }
    }

    @MainActor
    static func remove(from controller: UIViewController) {
        controller.children.filter { $0 is UIHostingController<ConnectionErrorView> }.forEach { $0.removeFromParent(); $0.view.removeFromSuperview() }
    }

    @MainActor
    static func present(on controller: UIViewController, failure: PageFailure, retry: (() -> Void)?) {
        remove(from: controller)
        // The button holds the controller weakly, not its own hosting controller: a closed error screen is freed.
        let host = UIHostingController(rootView: ConnectionErrorView(failure: failure) { [weak controller] in
            if let controller { remove(from: controller) }
            retry?()
        })
        controller.addChild(host)
        host.view.frame = controller.view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(host.view)
        host.didMove(toParent: controller)
    }
}
