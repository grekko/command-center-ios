import CompanionKit
@preconcurrency import HotwireNative
import ImageIO
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// The Session Chat's Composer (GLOSSARY): a native text box and Send held above the keyboard, for the Command
/// Center's `bridge--composer` (spec NV-9…19; the contract in the header comment of its `app/javascript/controllers/bridge/composer_controller.js`). The web
/// view ends above the bar, so the page never moves for the keyboard; the page hides its own form.
final class ComposerComponent: BridgeComponent {
    override class var name: String { "composer" }

    private var bar: ComposerBar?
    /// The one owner of the photos; the bar reads them from here and redraws when they change.
    private var state = ComposerState() {
        didSet { if state.photos != oldValue.photos { bar?.photosChanged() } }
    }
    private let drafts = ComposerDrafts()
    private weak var swipedScrollView: UIScrollView?
    private lazy var picker = ComposerPhotoPicker(
        onLibrary: { [weak self] providers in self?.addLibrary(providers) },
        onCamera: { [weak self] image in self?.addCamera(image) })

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
            if state.sending.sent(ok: data.ok, current: bar.text, photos: state.photos.ids) {
                bar.text = ""
                drafts[sessionId] = ""
                state.photos = ComposerPhotos()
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

    override func onViewDidAppear() { followKeyboardSwipe(bar != nil) }

    /// The web view is shared with the pages pushed after the chat, which keep their own scrolling.
    override func onViewWillDisappear() { followKeyboardSwipe(false) }

    /// A web text field that had the keyboard as the chat came (the Access login, a sheet's form that led here) would
    /// keep it open over the chat, which has no web text field of its own once its form is hidden. No window needed:
    /// on `connect` the chat may not be in one yet (a sheet closing).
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

    /// Each picked photo shows as a loading thumbnail until its scaled-down JPEG is in. A library photo is read from
    /// its file and scaled by ImageIO, so a 48 MP photo is never decoded at full size.
    private func addLibrary(_ providers: [NSItemProvider]) {
        for provider in providers {
            guard let id = state.photos.add() else { break }
            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] url, _ in
                let photo = url.flatMap(Self.prepare(file:))  // the file is gone once this returns
                Task { @MainActor in self?.loaded(id, photo) }
            }
        }
    }

    private func addCamera(_ image: UIImage) {
        guard let id = state.photos.add() else { return }
        Task.detached { [weak self] in
            let photo = Self.prepare(image)
            await self?.loaded(id, photo)
        }
    }

    private func loaded(_ id: UUID, _ photo: (jpeg: Data, thumbnail: UIImage)?) {
        if photo == nil { log.error("composer: photo not loaded") }
        bar?.thumbnails[id] = photo?.thumbnail
        state.photos.loaded(id, jpeg: photo?.jpeg)
    }

    /// A library photo, its long side at most 2048 px and upright (the EXIF orientation applied).
    nonisolated private static func prepare(file: URL) -> (jpeg: Data, thumbnail: UIImage)? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: ComposerImage.maxSide,
              ] as CFDictionary) else { return nil }
        return encode(UIImage(cgImage: image))
    }

    /// A camera photo, scaled to its long side at most 2048 px; drawing it applies its orientation.
    nonisolated private static func prepare(_ image: UIImage) -> (jpeg: Data, thumbnail: UIImage)? {
        let pixels = ComposerImage.scaledSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let size = CGSize(width: pixels.width, height: pixels.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return encode(UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) })
    }

    /// The JPEG sent, so a HEIC never reaches the server and the bridge reply stays small; and a thumbnail whose short
    /// side is 128 px (the tile fills with it).
    nonisolated private static func encode(_ scaled: UIImage) -> (jpeg: Data, thumbnail: UIImage)? {
        guard let jpeg = scaled.jpegData(compressionQuality: 0.8) else { return nil }
        let factor = min(1, 128 / min(scaled.size.width, scaled.size.height))
        let thumbnail = scaled.preparingThumbnail(of: CGSize(width: scaled.size.width * factor, height: scaled.size.height * factor))
        return (jpeg, thumbnail ?? scaled)
    }

    private var keyboardObservers: [NSObjectProtocol] = []

    isolated deinit { keyboardObservers.forEach(NotificationCenter.default.removeObserver) }

    /// While a keyboard is up the bar sits on the keyboard layout guide, which follows the swipe down (NV-12); otherwise
    /// on the safe area. The guide alone is wrong once a web text field's keyboard closed on a pushed page: it then
    /// reports 68 pt with no keyboard (34 pt up, iOS 26.5), until a keyboard opens again. Switched also while the chat
    /// is off screen, so it is right on Back.
    private func pinBar(to bar: ComposerBar, in view: UIView) {
        let onGuide = bar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        let onSafeArea = bar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        onSafeArea.isActive = true
        bar.bottomEdge = { [weak view] in
            guard let view else { return 0 }
            return onGuide.isActive ? view.keyboardLayoutGuide.layoutFrame.minY : view.safeAreaLayoutGuide.layoutFrame.maxY
        }
        for (name, up) in [(UIResponder.keyboardWillShowNotification, true), (UIResponder.keyboardWillHideNotification, false)] {
            keyboardObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak view] note in
                let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
                let curve = note.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 7
                MainActor.assumeIsolated {
                    guard let view, onGuide.isActive != up else { return }
                    (up ? onSafeArea : onGuide).isActive = false  // never both: the bottom outranks pageRoom
                    (up ? onGuide : onSafeArea).isActive = true
                    UIView.animate(withDuration: duration, delay: 0, options: UIView.AnimationOptions(rawValue: curve << 16)) {
                        view.layoutIfNeeded()
                    }
                }
            })
        }
    }

    /// The bar at the bottom or on the keyboard (`pinBar`), and Hotwire's visitable view (which holds the web view)
    /// ending above it.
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
        bar.onRemovePhoto = { [weak self] id in self?.state.photos.remove(id) }
        bar.photos = { [weak self] in self?.state.photos ?? ComposerPhotos() }
        bar.commands = { [weak self] in self?.state.commands ?? [] }
        bar.onPickCommand = { [weak self] command in
            guard let bar = self?.bar, let sessionId = self?.state.sessionId else { return }
            bar.text = command.filled
            self?.drafts[sessionId] = bar.text
            bar.edit()
        }
        view.addSubview(bar)
        view.constraints.filter { $0.firstItem === visitableView && $0.firstAttribute == .bottom }.forEach { $0.isActive = false }
        // In landscape with the keyboard open the text box gives way down to one line, so some of the conversation
        // stays visible; only the photos' row and the slash command list (one row at least) may take from those 80 pt.
        let pageRoom = bar.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 80)
        // Below UIKit's 999 that holds the keyboard layout guide on the keyboard, or the bar pushes the guide down.
        pageRoom.priority = .required - 2
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.background.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            visitableView.bottomAnchor.constraint(equalTo: bar.topAnchor),
            pageRoom,
        ])
        pinBar(to: bar, in: view)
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
    var onPickCommand: (ComposerCommand) -> Void = { _ in }

    /// The Session's slash commands, read from the component; the list above the bar shows the rows the text matches (NV-21).
    var commands: () -> [ComposerCommand] = { [] }
    /// Where the bar's bottom is pinned, in the superview: the keyboard's top, or with no keyboard up the safe area's
    /// bottom (the guide may be stale then, see `pinBar`).
    var bottomEdge: () -> CGFloat = { 0 }
    private let commandScroll = UIScrollView()
    private let commandStack = UIStackView()
    private var shownCommands: [ComposerCommand] = []
    private lazy var commandHeight = commandScroll.heightAnchor.constraint(equalToConstant: 0)

    /// Reaches from the bar's top to the screen's bottom, behind the home indicator and the keyboard's edge.
    let background = UIView()
    private let textView = ComposerTextView()
    private let placeholderLabel = UILabel()
    private let sendButton = UIButton(configuration: .filled())
    private let photoButton = UIButton(configuration: .plain())
    private let photoRow = UIStackView()
    private static let thumbnailSide: CGFloat = 64
    private lazy var textTop = textView.topAnchor.constraint(equalTo: topAnchor, constant: 8)
    private lazy var photoTop = photoRow.topAnchor.constraint(equalTo: topAnchor, constant: 8)
    private lazy var maxTextHeight = textView.font!.lineHeight * 6 + textView.textContainerInset.top + textView.textContainerInset.bottom
    /// The text's height up to six lines; below the web view's room, which wins (landscape).
    private lazy var textHeight: NSLayoutConstraint = {
        let height = textView.heightAnchor.constraint(equalToConstant: 36)
        height.priority = .required - 3
        return height
    }()

    var isEditing: Bool { textView.isFirstResponder }

    /// The photos attached, read from the component; a loaded one shows its thumbnail, one still loading a spinner.
    var photos: () -> ComposerPhotos = { ComposerPhotos() }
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
        textView.font = .systemFont(ofSize: 17)  // fixed 17 pt (spec NV-9)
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

        commandStack.translatesAutoresizingMaskIntoConstraints = false
        commandStack.axis = .vertical
        commandStack.isAccessibilityElement = false
        commandStack.accessibilityContainerType = .list
        commandStack.accessibilityLabel = String(localized: "composer.commands", defaultValue: "Commands")
        commandScroll.translatesAutoresizingMaskIntoConstraints = false
        commandScroll.isHidden = true
        commandScroll.addSubview(commandStack)
        addSubview(commandScroll)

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

            commandScroll.topAnchor.constraint(equalTo: topAnchor),
            commandScroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            commandScroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            commandHeight,
            commandStack.topAnchor.constraint(equalTo: commandScroll.contentLayoutGuide.topAnchor),
            commandStack.bottomAnchor.constraint(equalTo: commandScroll.contentLayoutGuide.bottomAnchor),
            commandStack.leadingAnchor.constraint(equalTo: commandScroll.frameLayoutGuide.leadingAnchor),
            commandStack.trailingAnchor.constraint(equalTo: commandScroll.frameLayoutGuide.trailingAnchor),
            photoTop,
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
        sizeCommandList()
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
        updateCommandList()
    }

    /// The rows for the text now, rebuilt only when they differ (layout calls this too).
    private func updateCommandList() {
        let rows = ComposerCommand.matching(textView.text, in: commands())
        guard rows != shownCommands else { return }
        shownCommands = rows
        commandStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for command in rows { commandStack.addArrangedSubview(commandRow(command)) }
        commandScroll.isHidden = rows.isEmpty
        commandScroll.contentOffset = .zero
        sizeCommandList()
    }

    private static let rowHeight: CGFloat = 44

    /// The list's height: its rows, at most half the room between the navigation bar and the bar without the list
    /// (the keyboard's top or the safe area's bottom, less the text box and the photos), but at least the first whole row: in
    /// landscape with the keyboard open it takes from the page's 80 pt (`pageRoom`), as the photos' row does.
    private func sizeCommandList() {
        guard let superview, !shownCommands.isEmpty else { return setCommandHeight(0) }
        let photosRow = photos().isEmpty ? 0 : Self.thumbnailSide + 8
        let barWithoutList = textHeight.constant + 16 + photosRow
        let room = bottomEdge() - superview.safeAreaInsets.top - barWithoutList
        func height(_ view: UIView) -> CGFloat {
            view.systemLayoutSizeFitting(CGSize(width: bounds.width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        }
        let firstRow = commandStack.arrangedSubviews.first.map(height) ?? 0  // one whole row always shows
        setCommandHeight(min(height(commandStack), max(firstRow, room / 2)))
    }

    private func setCommandHeight(_ height: CGFloat) {
        guard commandHeight.constant != height else { return }
        commandHeight.constant = height
        offsetForTopViews()
    }

    /// The photos and the text box sit under the list.
    private func offsetForTopViews() {
        photoTop.constant = commandHeight.constant + 8
        textTop.constant = commandHeight.constant + (photos().isEmpty ? 8 : 8 + Self.thumbnailSide + 8)
    }

    /// One row, at least 44 pt: `/name` monospaced and its hint in secondary colour, "This Project" for the Project's own skills, the description below.
    private func commandRow(_ command: ComposerCommand) -> UIView {
        let name = UILabel()
        name.font = .monospacedSystemFont(ofSize: 16, weight: .semibold)
        name.text = "/" + command.name
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.required, for: .horizontal)  // the hint gives way first
        name.setContentHuggingPriority(.required, for: .horizontal)
        let hint = UILabel()
        hint.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        hint.textColor = .secondaryLabel
        hint.text = command.hint
        hint.lineBreakMode = .byTruncatingTail
        let top = UIStackView(arrangedSubviews: [name, hint])
        top.spacing = 8
        let rows = UIStackView(arrangedSubviews: [top])
        rows.axis = .vertical
        rows.spacing = 2
        rows.isUserInteractionEnabled = false
        let project = command.project ? String(localized: "composer.commandProject", defaultValue: "This Project") : nil
        if let project {
            let mark = UILabel()
            mark.font = .systemFont(ofSize: 11, weight: .semibold)
            // the web's text-sky-700 dark:text-sky-400
            mark.textColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255, alpha: 1) : UIColor(red: 0x03 / 255, green: 0x69 / 255, blue: 0xA1 / 255, alpha: 1) }
            mark.text = project.uppercased()
            rows.addArrangedSubview(mark)
        }
        if let description = command.description {
            let label = UILabel()
            label.font = .systemFont(ofSize: 13)
            label.textColor = .secondaryLabel
            label.numberOfLines = 2
            label.text = description
            rows.addArrangedSubview(label)
        }
        rows.translatesAutoresizingMaskIntoConstraints = false
        let row = CommandRowControl()
        row.addSubview(rows)
        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = .separator
        row.addSubview(separator)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: row.topAnchor, constant: 6),
            rows.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -6),
            rows.leadingAnchor.constraint(equalTo: row.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            rows.trailingAnchor.constraint(equalTo: row.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.rowHeight),
            separator.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            separator.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),
        ])
        row.isAccessibilityElement = true
        row.accessibilityTraits = .button
        row.accessibilityLabel = [name.text, command.hint, project, command.description].compactMap { $0 }.joined(separator: ", ")
        row.addAction(UIAction { [weak self] _ in self?.onPickCommand(command) }, for: .touchUpInside)
        return row
    }

    private func updateSend() {
        let photos = photos()
        sendButton.isEnabled = !isSending && photos.canSend(text: textView.text)
        photoButton.isEnabled = photos.remaining > 0
    }

    func photosChanged() {
        let photos = photos()
        thumbnails = thumbnails.filter { photos.ids.contains($0.key) }
        photoRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for id in photos.ids { photoRow.addArrangedSubview(thumbnail(id)) }
        photoRow.isHidden = photos.isEmpty
        offsetForTopViews()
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

/// A row of the slash command list: grey while pressed.
final class CommandRowControl: UIControl {
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? .systemGray5 : nil }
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

/// The pickers behind the photo button (spec NV-19): the library hands over item providers, the camera its image.
@MainActor
final class ComposerPhotoPicker: NSObject, PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let onLibrary: ([NSItemProvider]) -> Void
    private let onCamera: (UIImage) -> Void

    init(onLibrary: @escaping ([NSItemProvider]) -> Void, onCamera: @escaping (UIImage) -> Void) {
        (self.onLibrary, self.onCamera) = (onLibrary, onCamera)
    }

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
        onLibrary(results.map(\.itemProvider))
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        if let image = info[.originalImage] as? UIImage { onCamera(image) }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
}
