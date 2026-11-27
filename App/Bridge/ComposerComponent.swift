import CompanionKit
@preconcurrency import HotwireNative
import UIKit

/// The Session Chat's Composer (GLOSSARY): a native text box and Send held above the keyboard, for the Command
/// Center's `bridge--composer` (spec NV-9…17; its docs/plans/native-session-chat.md, "The Composer contract"). The web
/// view ends above the bar, so the page never moves for the keyboard; the page hides its own form.
final class ComposerComponent: BridgeComponent {
    override class var name: String { "composer" }

    private var bar: ComposerBar?
    private var state = ComposerState()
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
            bar.text = state.connect(data, current: bar.text, drafts: drafts)
            bar.placeholder = data.placeholder
            bar.isSending = false
            followKeyboardSwipe(true)
            resignWebEditing()
        case "sent":
            guard let data: ComposerSent = message.data(), let bar, let sessionId = state.sessionId else { return }
            if state.sending.sent(ok: data.ok, current: bar.text) {
                bar.text = ""
                drafts[sessionId] = ""
            }
            bar.isSending = false
        case "edit":
            guard let data: ComposerEdit = message.data(), let bar, let sessionId = state.sessionId else { return }
            bar.text = data.appended(to: bar.text)
            drafts[sessionId] = bar.text
            bar.edit()
        default:
            break
        }
    }

    override func onViewDidAppear() {
        followKeyboardSwipe(bar != nil)
        if bar != nil { resignWebEditing() }
    }

    /// The web view is shared with the pages pushed after the chat, which keep their own scrolling.
    override func onViewWillDisappear() { followKeyboardSwipe(false) }

    /// A web text field that had the keyboard as the chat came (Discuss in a Proposal's sheet, the Access login) stays
    /// first responder and holds the keyboard layout guide, so the bar, 34 pt up. The chat has no web text field of its
    /// own once its form is hidden. No window needed: on `connect` the chat may not be in one yet (the sheet closing).
    private func resignWebEditing() {
        guard bar?.isEditing == false else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// A swipe down on the conversation pulls the keyboard away. The page scrolls the window, so the web view's
    /// scroll view is the conversation's.
    private func followKeyboardSwipe(_ on: Bool) {
        if on { swipedScrollView = viewController?.visitableView.webView?.scrollView }
        // The one set before: Hotwire may have moved the web view to the next page's controller already.
        swipedScrollView?.keyboardDismissMode = on ? .interactive : .none
    }

    private func send() {
        guard let bar, !state.sending.isSending, bar.hasText else { return }
        log.debug("composer: send")
        state.sending.send(bar.text)
        bar.isSending = true
        reply(to: "connect", with: ComposerSend(text: bar.text)) { [weak self] result in
            guard case .success(true) = result else {
                log.error("composer: reply not sent")
                Task { @MainActor in
                    self?.state.sending = ComposerSending()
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
            guard let sessionId = self?.state.sessionId else { return }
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
            // In landscape with the keyboard open the text box gives way, so some of the conversation stays visible.
            bar.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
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
    /// The text's height up to six lines; below required, so the web view's room wins (landscape).
    private lazy var textHeight: NSLayoutConstraint = {
        let height = textView.heightAnchor.constraint(equalToConstant: 36)
        height.priority = .required - 1
        return height
    }()

    var isEditing: Bool { textView.isFirstResponder }

    var hasText: Bool { !textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// After an `edit`: the text box has the keyboard, the cursor at the end (as the web text box does).
    func edit() {
        textView.becomeFirstResponder()
        textView.selectedRange = NSRange(location: (textView.text as NSString).length, length: 0)
        textView.scrollRangeToVisible(textView.selectedRange)
    }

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
            textHeight,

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
        let width = textView.bounds.width
        let fits = width > 0 ? textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height : 0
        let height = max(36, min(fits.rounded(.up), maxTextHeight))
        if textHeight.constant != height { textHeight.constant = height }
        updateSend()
    }

    private func updateSend() {
        sendButton.isEnabled = !isSending && hasText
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
