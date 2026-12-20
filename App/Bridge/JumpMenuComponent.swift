import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// The Jump Menu (spec NV-23…31): a `list.bullet` button at the top right of the dashboard's navigation bar whose menu
/// lists every Project card, after Hotwire Native's demo `overflow-menu`; on Chats it lists the Projects whose Orchestrator
/// runs. A choice replies to `connect` with the id; the page scrolls to that card or, on Chats, opens that chat. The button is created once and reads the list as the menu opens, so a
/// `connect` after a morph never replaces it under an open menu.
final class JumpMenuComponent: BridgeComponent {
    override class var name: String { "jump-menu" }

    private var menu = JumpMenu()
    private weak var button: UIBarButtonItem?

    private var viewController: UIViewController? {
        delegate?.destination as? UIViewController
    }

    override func onReceive(message: Message) {
        guard message.event == "connect" else { return }
        menu.connect(message.data() ?? JumpMenuConnect(items: []))
        log.debug("jump-menu: \(self.menu.items.count) items")
        showOrRemoveButton()
    }

    /// A new document starts loading in this page (pull to refresh, a retry): the button belonged to the old one, and the
    /// new one sends `connect` again if it has a Jump Menu (NV-26). A morph loads no document and keeps the button.
    func pageWillLoad() {
        log.debug("jump-menu: page loads anew")
        menu.connect(JumpMenuConnect(items: []))
        showOrRemoveButton()
    }

    private func showOrRemoveButton() {
        guard let navigationItem = viewController?.navigationItem else { return }
        if !menu.showsButton {
            if let button, navigationItem.rightBarButtonItem === button { navigationItem.rightBarButtonItem = nil }
        } else if button == nil {
            let button = UIBarButtonItem(image: UIImage(systemName: "list.bullet"), menu: UIMenu(children: [
                UIDeferredMenuElement.uncached { [weak self] completion in
                    completion(self?.menu.items.map { item in
                        UIAction(title: item.title) { _ in self?.reply(to: "connect", with: JumpMenuSelection(id: item.id)) }
                    } ?? [])
                },
            ]))
            // NV-30: on Chats the menu opens an Orchestrator's chat (NV-29), not a card.
            let onChats = URL(string: delegate?.location ?? "")?.path == "/chats"
            button.accessibilityLabel = onChats
                ? String(localized: "jumpMenu.button.chats", defaultValue: "Open Orchestrator Chat")
                : String(localized: "jumpMenu.button", defaultValue: "Jump to Project")
            navigationItem.rightBarButtonItem = button
            self.button = button
        }
        (viewController as? PageViewController)?.showLowQuota()
    }
}
