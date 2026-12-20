import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// A sheet form's submit button as a native button on the right of the sheet's bar ("Start" in ＋ Change Request), after
/// Hotwire Native's demo `form` component (spec NV-1…3). Greyed out while the form is sent, a swipe can't close
/// the sheet then, and a success haptic plays when the answer closes the sheet.
final class FormComponent: BridgeComponent {
    override class var name: String { "form" }

    private weak var submitItem: UIBarButtonItem?
    private var submission = FormSubmission()

    private var viewController: UIViewController? {
        delegate?.destination as? UIViewController
    }

    override func onReceive(message: Message) {
        log.debug("form: \(message.event, privacy: .public)")
        submission.receive(message.event)
        switch message.event {
        case "connect":
            guard let data: FormConnect = message.data() else { return }
            showSubmitItem(titled: data.submitTitle)
        case "submitDisabled", "submitEnabled":
            submitItem?.isEnabled = !submission.isSending
            viewController?.isModalInPresentation = submission.isSending
        default:
            break
        }
    }

    /// Closed by the app after the answer, not by a swipe (a failed send also ends in `submitEnabled`, and the swipe
    /// that follows must not sound like success). Whether the answer succeeded shows in the redirect Hotwire routes
    /// once the sheet is gone: /refresh_historical_location, with `alert=1` when it failed (#491).
    override func onViewWillDisappear() {
        guard submission.isAnswered, let viewController,
              viewController.isBeingDismissed || viewController.navigationController?.isBeingDismissed == true,
              viewController.transitionCoordinator?.isInteractive != true
        else { return }
        let submission = submission
        weak let window = viewController.view.window
        AppRouter.shared.onSheetAnswer = { answer in
            guard submission.succeeded(closedBy: answer), let window else {
                log.info("form: sheet closed by \(answer.absoluteString, privacy: .public), no haptic")
                return
            }
            log.info("form: sheet closed by \(answer.absoluteString, privacy: .public), success haptic")
            UINotificationFeedbackGenerator(view: window).notificationOccurred(.success)
        }
    }

    private func showSubmitItem(titled title: String) {
        let item = UIBarButtonItem(title: title, primaryAction: UIAction { [weak self] _ in
            log.debug("form: submit tapped")
            self?.reply(to: "connect")
        })
        item.style = .prominent
        viewController?.navigationItem.rightBarButtonItem = item
        submitItem = item
        (viewController as? PageViewController)?.showLowQuota()
    }
}
