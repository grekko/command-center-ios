import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// A sheet form's submit button as a native button on the right of the sheet's bar ("Start" in ＋ Task), after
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

    override func onViewWillDisappear() {
        guard submission.isAnswered, let viewController,
              viewController.isBeingDismissed || viewController.navigationController?.isBeingDismissed == true
        else { return }
        log.info("form: sheet closed by its answer, success haptic")
        UINotificationFeedbackGenerator(view: viewController.view).notificationOccurred(.success)
    }

    private func showSubmitItem(titled title: String) {
        let item = UIBarButtonItem(title: title, primaryAction: UIAction { [weak self] _ in
            self?.reply(to: "connect")
        })
        item.style = .prominent
        viewController?.navigationItem.rightBarButtonItem = item
        submitItem = item
    }
}
