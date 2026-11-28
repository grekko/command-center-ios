import CompanionKit
@preconcurrency import HotwireNative
import PhotosUI
import UIKit

/// The Session Chat's Composer (GLOSSARY): a native text box and Send held above the keyboard, for the Command
/// Center's `bridge--composer` (spec NV-9…19; its docs/plans/native-session-chat.md, "The Composer contract"). The web
/// view ends above the bar, so the page never moves for the keyboard; the page hides its own form.
final class ComposerComponent: BridgeComponent {
    override class var name: String { "composer" }

    private var bar: ComposerBar?
    private var state = ComposerState()
    private let drafts = ComposerDrafts()
    private weak var swipedScrollView: UIScrollView?
    private lazy var picker = ComposerPhotoPicker { [weak self] providers in self?.add(providers) }

    private var viewController: (UIViewController & Visitable)? {
        delegate?.destination as? UIViewController & Visitable
    }

    override func onReceive(message: Message) {
        log.debug("composer: \(message.event, privacy: .public)")
        switch message.event {
        case "connect":
            guard let data: ComposerConnect = message.data(), let bar = bar ?? installBar() else { return }
            bar.text = state.connect(data, current: bar.text, drafts: drafts)
            bar.photos = state.photos
            bar.placeholder = data.placeholder
            bar.isSending = false
            followKeyboardSwipe(true)
            resignWebEditing()
        case "sent":
            guard let data: ComposerSent = message.data(), let bar, let sessionId = state.sessionId else { return }
            if state.sending.sent(ok: data.ok, current: bar.text, photos: state.photos.ids) {
                bar.text = ""
                drafts[sessionId] = ""
                state.photos = ComposerPhotos()
                bar.photos = state.photos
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
        guard let bar, !state.sending.isSending, state.photos.canSend(text: bar.text) else { return }
        log.debug("composer: send, \(self.state.photos.ids.count) photos")
        state.sending.send(bar.text, photos: state.photos.ids)
        bar.isSending = true
        reply(to: "connect", with: ComposerSend(text: bar.text, images: state.photos.images)) { [weak self] result in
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

    /// Photo Library (no permission needed) or Take Photo (the camera; `NSCameraUsageDescription`), spec NV-19.
    private func presentPicker(camera: Bool) {
        guard let viewController, state.photos.remaining > 0 else { return }
        viewController.present(camera ? picker.camera() : picker.library(limit: state.photos.remaining), animated: true)
    }

    /// Each picked photo shows as a loading thumbnail until its scaled-down JPEG is in.
    private func add(_ providers: [NSItemProvider]) {
        for provider in providers {
            guard let id = state.photos.add() else { break }
            provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                let photo = (object as? UIImage).flatMap(Self.prepare)
                Task { @MainActor in self?.loaded(id, photo) }
            }
        }
        bar?.photos = state.photos
    }

    private func loaded(_ id: UUID, _ photo: (jpeg: Data, thumbnail: UIImage)?) {
        if photo == nil { log.error("composer: photo not loaded") }
        state.photos.loaded(id, jpeg: photo?.jpeg)
        bar?.thumbnails[id] = photo?.thumbnail
        bar?.photos = state.photos
    }

    /// A JPEG of the photo, its long side at most 2048 px, so a HEIC never reaches the server and the bridge reply
    /// stays small; and its thumbnail.
    nonisolated private static func prepare(_ image: UIImage) -> (jpeg: Data, thumbnail: UIImage)? {
        let pixels = ComposerImage.scaledSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let size = CGSize(width: pixels.width, height: pixels.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let scaled = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = scaled.jpegData(compressionQuality: 0.8) else { return nil }
        return (jpeg, scaled.preparingThumbnail(of: CGSize(width: 128, height: 128 * size.height / size.width)) ?? scaled)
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
        bar.onPick = { [weak self] camera in self?.presentPicker(camera: camera) }
        bar.onRemovePhoto = { [weak self] id in
            guard let self else { return }
            state.photos.remove(id)
            self.bar?.photos = state.photos
        }
        view.addSubview(bar)
        view.constraints.filter { $0.firstItem === visitableView && $0.firstAttribute == .bottom }.forEach { $0.isActive = false }
        // In landscape with the keyboard open the text box gives way down to one line, so some of the conversation
        // stays visible; only the photos' row may take from those 80 pt.
        let pageRoom = bar.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 80)
        pageRoom.priority = .required - 1
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            bar.background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            visitableView.bottomAnchor.constraint(equalTo: bar.topAnchor),
            pageRoom,
        ])
        self.bar = bar
        return bar
    }
}

/// The Composer's view: the photo button, a 17 pt text box that grows to six lines and then scrolls, and Send; the
/// photos attached show as thumbnails above the text box. Return is a new line; Cmd+Return (a hardware keyboard) sends.
final class ComposerBar: UIView, UITextViewDelegate {
    var onChange: (String) -> Void = { _ in }
    var onSend: () -> Void = {}
    /// true: Take Photo, false: Photo Library.
    var onPick: (Bool) -> Void = { _ in }
    var onRemovePhoto: (UUID) -> Void = { _ in }

    /// Reaches from the bar's top to the screen's bottom, behind the home indicator and the keyboard's edge.
    let background = UIView()
    private let textView = ComposerTextView()
    private let placeholderLabel = UILabel()
    private let sendButton = UIButton(configuration: .filled())
    private let photoButton = UIButton(configuration: .plain())
    private let photoRow = UIStackView()
    private static let thumbnailSide: CGFloat = 64
    private lazy var textTop = textView.topAnchor.constraint(equalTo: topAnchor, constant: 8)
    private lazy var maxTextHeight = textView.font!.lineHeight * 6 + textView.textContainerInset.top + textView.textContainerInset.bottom
    /// The text's height up to six lines; below the web view's room, which wins (landscape).
    private lazy var textHeight: NSLayoutConstraint = {
        let height = textView.heightAnchor.constraint(equalToConstant: 36)
        height.priority = .required - 2
        return height
    }()

    var isEditing: Bool { textView.isFirstResponder }

    /// The photos attached; a loaded one shows its thumbnail, one still loading a spinner.
    var photos = ComposerPhotos() {
        didSet { showPhotos() }
    }
    var thumbnails: [UUID: UIImage] = [:]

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

        photoButton.translatesAutoresizingMaskIntoConstraints = false
        photoButton.configuration?.image = UIImage(systemName: "photo.on.rectangle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20))
        photoButton.accessibilityLabel = String(localized: "composer.photo", defaultValue: "Add Photo")
        photoButton.showsMenuAsPrimaryAction = true
        // Built at each tap: whether there is a camera is asked then.
        photoButton.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in
            var items = [UIAction(title: String(localized: "composer.photoLibrary", defaultValue: "Photo Library"),
                                  image: UIImage(systemName: "photo.on.rectangle")) { _ in self?.onPick(false) }]
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                items.append(UIAction(title: String(localized: "composer.takePhoto", defaultValue: "Take Photo"),
                                      image: UIImage(systemName: "camera")) { _ in self?.onPick(true) })
            }
            completion(items)
        }])
        addSubview(photoButton)

        photoRow.translatesAutoresizingMaskIntoConstraints = false
        photoRow.spacing = 8
        photoRow.isHidden = true
        addSubview(photoRow)

        let margins = safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.topAnchor.constraint(equalTo: background.topAnchor),
            separator.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),

            photoButton.leadingAnchor.constraint(equalTo: margins.leadingAnchor, constant: 4),
            photoButton.bottomAnchor.constraint(equalTo: textView.bottomAnchor),
            photoButton.widthAnchor.constraint(equalToConstant: 44),
            photoButton.heightAnchor.constraint(equalToConstant: 36),

            photoRow.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            photoRow.leadingAnchor.constraint(equalTo: textView.leadingAnchor),
            photoRow.heightAnchor.constraint(equalToConstant: Self.thumbnailSide),

            textTop,
            textView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            textView.leadingAnchor.constraint(equalTo: photoButton.trailingAnchor, constant: 4),
            textHeight,
            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 24),  // one line, always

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
        sendButton.isEnabled = !isSending && photos.canSend(text: textView.text)
        photoButton.isEnabled = photos.remaining > 0
    }

    private func showPhotos() {
        thumbnails = thumbnails.filter { photos.ids.contains($0.key) }
        photoRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for id in photos.ids { photoRow.addArrangedSubview(thumbnail(id)) }
        photoRow.isHidden = photos.isEmpty
        textTop.constant = photos.isEmpty ? 8 : 8 + Self.thumbnailSide + 8
        updateSend()
    }

    /// A photo's thumbnail (a spinner while it loads) with ✕ in its corner, which drops it.
    private func thumbnail(_ id: UUID) -> UIView {
        let side = Self.thumbnailSide
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .secondarySystemBackground
        view.layer.cornerRadius = 10
        view.layer.cornerCurve = .continuous
        view.clipsToBounds = true
        let content: UIView
        if let image = thumbnails[id] {
            let imageView = UIImageView(image: image)
            imageView.contentMode = .scaleAspectFill
            content = imageView
        } else {
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            content = spinner
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(content)

        let remove = UIButton(configuration: .plain())
        remove.translatesAutoresizingMaskIntoConstraints = false
        remove.configuration?.image = UIImage(systemName: "xmark.circle.fill")
        remove.configuration?.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(paletteColors: [.white, .black.withAlphaComponent(0.6)])
        remove.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 12, trailing: 4)
        remove.accessibilityLabel = String(localized: "composer.removePhoto", defaultValue: "Remove Photo")
        remove.addAction(UIAction { [weak self] _ in self?.onRemovePhoto(id) }, for: .primaryActionTriggered)
        view.addSubview(remove)

        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: side),
            view.heightAnchor.constraint(equalToConstant: side),
            content.topAnchor.constraint(equalTo: view.topAnchor),
            content.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            remove.topAnchor.constraint(equalTo: view.topAnchor),
            remove.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            remove.widthAnchor.constraint(equalToConstant: 40),
            remove.heightAnchor.constraint(equalToConstant: 40),
        ])
        return view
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

/// The pickers behind the photo button: each hands over what was picked as item providers (spec NV-19).
@MainActor
final class ComposerPhotoPicker: NSObject, PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let onPick: ([NSItemProvider]) -> Void

    init(onPick: @escaping ([NSItemProvider]) -> Void) { self.onPick = onPick }

    func library(limit: Int) -> UIViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = limit
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        return picker
    }

    func camera() -> UIViewController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        return picker
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        onPick(results.map(\.itemProvider))
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        if let image = info[.originalImage] as? UIImage { onPick([NSItemProvider(object: image)]) }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
}
