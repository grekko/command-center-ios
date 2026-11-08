import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// A web menu (a Worker card's End, Stop, Restart, …) as a native action sheet, after Hotwire Native's demo `menu`
/// component (spec NV-4…6). End and Stop show in red; the chosen item's index goes back to the page, which clicks
/// that element, so its `data-turbo-confirm` still asks (as a native alert) before anything happens.
final class MenuComponent: BridgeComponent {
    override class var name: String { "menu" }

    private var viewController: UIViewController? {
        delegate?.destination as? UIViewController
    }

    override func onReceive(message: Message) {
        guard message.event == "display", let data: MenuDisplay = message.data(), let viewController else { return }
        let sheet = UIAlertController(title: data.title, message: nil, preferredStyle: .actionSheet)
        for item in data.items {
            sheet.addAction(UIAlertAction(title: item.title, style: item.destructive ? .destructive : .default) { [weak self] _ in
                self?.reply(to: "display", with: MenuSelection(selectedIndex: item.index))
            })
        }
        sheet.addAction(UIAlertAction(title: String(localized: "menu.cancel", defaultValue: "Cancel"), style: .cancel))

        // Anchors the sheet where it is shown as a popover (iPad, and iPhone since iOS 26): the tapped element,
        // whose rect the page measures without the bar's inset; the whole view if the page sent none.
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = viewController.view
            popover.sourceRect = viewController.view.bounds
            if let source = data.source, let webView = (viewController as? Visitable)?.visitableView.webView {
                let top = webView.scrollView.adjustedContentInset.top
                popover.sourceRect = CGRect(x: source.x, y: source.y + top, width: source.width, height: source.height)
            }
        }
        viewController.present(sheet, animated: true)
    }
}
