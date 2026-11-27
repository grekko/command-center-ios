import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// The Session Chat's Composer (GLOSSARY): a native text box and Send held above the keyboard, for the Command
/// Center's `bridge--composer` (spec NV-9…14; its docs/plans/native-session-chat.md, "The Composer contract"). The web
/// view ends above the bar, so the page never moves for the keyboard; the page hides its own form.
final class ComposerComponent: BridgeComponent {
    override class var name: String { "composer" }

    private var bar: ComposerBar?
    private var sessionId: String?
    private var sending = ComposerSending()
    private let drafts = ComposerDrafts()
    private weak var swipedScrollView: UIScrollView?

    private var viewController: (UIViewController & Visitable)? {
        delegate?.destination as? UIViewController & Visitable
    }

    override func onReceive(message: Message) {
        log.debug("composer: \(message.event, privacy: .public)")
        switch message.event {
        case "connect":
            guard let data: ComposerConnect = message.data(), let bar = bar ?? installBar() else { return }
            sending = ComposerSending()  // a new page: a send the old one didn't answer is over
            if sessionId != data.sessionId {
                sessionId = data.sessionId
                bar.text = drafts[data.sessionId]
            }
            bar.placeholder = data.placeholder
            bar.isSending = false
            followKeyboardSwipe(true)
            // A web text field that had the keyboard as the chat came (Discuss in a Proposal's sheet, the Access
            // login) stays first responder without a keyboard, and holds the keyboard layout guide, so the bar,
            // 35 pt up. The chat has no web text field of its own once its form is hidden.
            if !bar.isEditing { viewController?.view.window?.endEditing(true) }
        case "sent":
            guard let data: ComposerSent = message.data(), let bar, let sessionId else { return }
            if sending.sent(ok: data.ok, current: bar.text) {
                bar.text = ""
                drafts[sessionId] = ""
            }
            bar.isSending = false
        default:
            break
        }
    }

    override func onViewDidAppear() { followKeyboardSwipe(bar != nil) }

    /// The web view is shared with the pages pushed after the chat, which keep their own scrolling.
    override func onViewWillDisappear() { followKeyboardSwipe(false) }

    /// A swipe down on the conversation pulls the keyboard away. The page scrolls the window, so the web view's
    /// scroll view is the conversation's.
    private func followKeyboardSwipe(_ on: Bool) {
        if on { swipedScrollView = viewController?.visitableView.webView?.scrollView }
        // The one set before: Hotwire may have moved the web view to the next page's controller already.
        swipedScrollView?.keyboardDismissMode = on ? .interactive : .none
    }

    private func send() {
        guard let bar, !sending.isSending, !bar.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        log.debug("composer: send")
        sending.send(bar.text)
        bar.isSending = true
        reply(to: "connect", with: ComposerSend(text: bar.text)) { [weak self] result in
            guard case .success(true) = result else {
                log.error("composer: reply not sent")
                Task { @MainActor in
                    self?.sending = ComposerSending()
                    self?.bar?.isSending = false
                }
                return
            }
        }
    }

    /// The bar on the keyboard layout guide, and Hotwire's visitable view (which holds the web view) ending above it.
    private func installBar() -> ComposerBar? {
        guard let viewController else { return nil }
        let view: UIView = viewController.view
        let visitableView = viewController.visitableView
        let bar = ComposerBar()
        bar.onChange = { [weak self] text in
            guard let sessionId = self?.sessionId else { return }
            self?.drafts[sessionId] = text
        }
        bar.onSend = { [weak self] in self?.send() }
        view.addSubview(bar)
        view.constraints.filter { $0.firstItem === visitableView && $0.firstAttribute == .bottom }.forEach { $0.isActive = false }
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            bar.background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            visitableView.bottomAnchor.constraint(equalTo: bar.topAnchor),
        ])
        self.bar = bar
        return bar
    }
}

/// The Composer's view: a 17 pt text box that grows to six lines and then scrolls, and Send. Return is a new line;
/// Cmd+Return (a hardware keyboard) sends.
final class ComposerBar: UIView, UITextViewDelegate {
    var onChange: (String) -> Void = { _ in }
    var onSend: () -> Void = {}

    /// Reaches from the bar's top to the screen's bottom, behind the home indicator and the keyboard's edge.
    let background = UIView()
    private let textView = ComposerTextView()
    private let placeholderLabel = UILabel()
    private let sendButton = UIButton(configuration: .filled())
    private lazy var maxTextHeight = textView.font!.lineHeight * 6 + textView.textContainerInset.top + textView.textContainerInset.bottom
    private lazy var textHeight = textView.heightAnchor.constraint(equalToConstant: maxTextHeight)

    var isEditing: Bool { textView.isFirstResponder }

    var text: String {
        get { textView.text }
        set { textView.text = newValue; textChanged() }
    }

    var placeholder: String {
        get { placeholderLabel.text ?? "" }
        set { placeholderLabel.text = newValue }
    }

    /// From the Send tap to `sent`: Send is greyed out, the text box stays editable.
    var isSending = false {
        didSet { updateSend() }
    }

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        background.translatesAutoresizingMaskIntoConstraints = false
        background.backgroundColor = .systemBackground
        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = .separator
        background.addSubview(separator)
        addSubview(background)

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.font = .systemFont(ofSize: 17)  // fixed: A− / A+ size the conversation only
        textView.adjustsFontForContentSizeCategory = false
        textView.isScrollEnabled = false
        // Its own height wins over the web view's, which has none of its own: the web view gives way, not the text box.
        textView.setContentHuggingPriority(.required, for: .vertical)
        textView.backgroundColor = .secondarySystemBackground
        textView.layer.cornerRadius = 18
        textView.layer.cornerCurve = .continuous
        textView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        textView.delegate = self
        textView.onCommandReturn = { [weak self] in self?.onSend() }
        textView.accessibilityLabel = String(localized: "composer.message", defaultValue: "Message")
        addSubview(textView)

        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.font = textView.font
        placeholderLabel.textColor = .placeholderText
        placeholderLabel.isAccessibilityElement = false
        textView.addSubview(placeholderLabel)

        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.configuration?.image = UIImage(systemName: "arrow.up", withConfiguration: UIImage.SymbolConfiguration(weight: .semibold))
        sendButton.configuration?.cornerStyle = .capsule
        sendButton.accessibilityLabel = String(localized: "composer.send", defaultValue: "Send")
        sendButton.addAction(UIAction { [weak self] _ in self?.onSend() }, for: .primaryActionTriggered)
        addSubview(sendButton)

        let margins = safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.topAnchor.constraint(equalTo: background.topAnchor),
            separator.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),

            textView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            textView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            textView.leadingAnchor.constraint(equalTo: margins.leadingAnchor, constant: 12),
            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),

            sendButton.leadingAnchor.constraint(equalTo: textView.trailingAnchor, constant: 8),
            sendButton.trailingAnchor.constraint(equalTo: margins.trailingAnchor, constant: -12),
            sendButton.bottomAnchor.constraint(equalTo: textView.bottomAnchor),
            sendButton.widthAnchor.constraint(equalToConstant: 36),
            sendButton.heightAnchor.constraint(equalToConstant: 36),

            placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: textView.textContainerInset.top),
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor,
                                                      constant: textView.textContainerInset.left + textView.textContainer.lineFragmentPadding),
        ])
        updateSend()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        textChanged()  // the width changed (a rotation, iPad split view): the six lines may now fit, or not
    }

    func textViewDidChange(_ textView: UITextView) {
        textChanged()
        onChange(textView.text)
    }

    private func textChanged() {
        placeholderLabel.isHidden = !textView.text.isEmpty
        // Grows with its text up to six lines, then keeps that height and scrolls.
        let tall = textView.sizeThatFits(CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)).height > maxTextHeight
        if tall != textView.isScrollEnabled {
            textView.isScrollEnabled = tall
            textHeight.isActive = tall
            textView.invalidateIntrinsicContentSize()
        }
        updateSend()
    }

    private func updateSend() {
        sendButton.isEnabled = !isSending && !textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Sends on Cmd+Return, as Cmd+Enter does on the web; plain Return stays a new line.
final class ComposerTextView: UITextView {
    var onCommandReturn: () -> Void = {}

    override var keyCommands: [UIKeyCommand]? {
        let send = UIKeyCommand(title: String(localized: "composer.send", defaultValue: "Send"),
                                action: #selector(commandReturn), input: "\r", modifierFlags: .command)
        send.wantsPriorityOverSystemBehavior = true
        return [send]
    }

    @objc private func commandReturn() { onCommandReturn() }
}
