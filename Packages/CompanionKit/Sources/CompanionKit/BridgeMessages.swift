import Foundation

// Message data of the app's bridge components; `form` and `menu` in the shapes of Hotwire Native's demo app
// (hotwire-native-ios Demo/Bridge and hotwire-native-demo's bridge controllers), which the
// Command Center's `bridge--form` and `bridge--menu` follow (Handoff #491, spec native-controls.md).

/// The `form` component's `connect`: the title of the form's submit button, shown in the sheet's bar.
public struct FormConnect: Decodable, Equatable, Sendable {
    public let submitTitle: String
}

/// One sheet form's submission as its `form` messages tell it: `submitDisabled` when Turbo starts sending,
/// `submitEnabled` once the answer is in, `connect` again when the form renders anew (a 422 keeps the sheet).
/// A sheet that closes while answered was closed by that answer, not by a swipe (spec NV-3).
public struct FormSubmission: Equatable, Sendable {
    private enum Phase: Equatable, Sendable { case idle, sending, answered }
    private var phase = Phase.idle

    public init() {}

    public var isSending: Bool { phase == .sending }
    public var isAnswered: Bool { phase == .answered }

    /// Whether a sheet closed by `url`, the answer's redirect, closed after a successful submit (spec NV-3). The Command
    /// Center answers with /refresh_historical_location, adding `alert=1` when the submit failed (#491).
    public func succeeded(closedBy url: URL) -> Bool {
        guard isAnswered, url.path() == "/refresh_historical_location" else { return false }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return !query.contains { $0.name == "alert" && $0.value == "1" }
    }

    public mutating func receive(_ event: String) {
        switch event {
        case "connect": phase = .idle
        case "submitDisabled": phase = .sending
        case "submitEnabled" where phase == .sending: phase = .answered
        default: break
        }
    }
}

/// The `menu` component's `display`. The demo sends a `title` and a `source` (the tapped element's rect, for an
/// iPad popover); both are optional here, so a Command Center trigger without them still shows its menu.
public struct MenuDisplay: Decodable, Equatable, Sendable {
    public let title: String?
    public let items: [Item]
    public let source: Source?

    public struct Item: Decodable, Equatable, Sendable {
        public let title: String
        /// The item's place among the web side's item targets, which the reply names.
        public let index: Int
        /// End and Stop: shown in red. Not in the demo; accepted as `true` or `"true"` (a raw `data-bridge-destructive`).
        public let destructive: Bool

        public init(title: String, index: Int, destructive: Bool = false) {
            self.title = title
            self.index = index
            self.destructive = destructive
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            title = try c.decode(String.self, forKey: .title)
            index = try c.decode(Int.self, forKey: .index)
            destructive = (try? c.decode(Bool.self, forKey: .destructive))
                ?? ((try? c.decode(String.self, forKey: .destructive)) == "true")
        }

        private enum CodingKeys: String, CodingKey { case title, index, destructive }
    }

    public struct Source: Decodable, Equatable, Sendable {
        public let x, y, width, height: Double

        public init(x: Double, y: Double, width: Double, height: Double) {
            (self.x, self.y, self.width, self.height) = (x, y, width, height)
        }
    }
}

/// The `menu` component's reply to `display`: the chosen item's index, whose element the web side clicks.
public struct MenuSelection: Encodable, Sendable {
    public let selectedIndex: Int

    public init(selectedIndex: Int) { self.selectedIndex = selectedIndex }
}

// The `composer` component: the Session Chat's Composer (GLOSSARY), the Command Center's `bridge--composer`
// (the contract in the header comment of the Command Center's app/javascript/controllers/bridge/composer_controller.js).

/// `connect`, once per page load: show the Composer for this Session.
public struct ComposerConnect: Decodable, Equatable, Sendable {
    public let sessionId: String
    public let placeholder: String
    /// The Session's slash commands; none when the Command Center doesn't send them yet.
    public let commands: [ComposerCommand]

    public init(sessionId: String, placeholder: String, commands: [ComposerCommand] = []) {
        (self.sessionId, self.placeholder, self.commands) = (sessionId, placeholder, commands)
    }

    private enum CodingKeys: String, CodingKey { case sessionId, placeholder, commands }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        (sessionId, placeholder) = (try c.decode(String.self, forKey: .sessionId), try c.decode(String.self, forKey: .placeholder))
        // Lenient: one malformed entry must not take the whole Composer down with it, so the list is simply none.
        commands = (try? c.decodeIfPresent([ComposerCommand].self, forKey: .commands)) ?? []
    }
}

/// One skill or Claude Code command of the slash command list (the Command Center's `SlashCommands.for`).
public struct ComposerCommand: Decodable, Equatable, Sendable {
    public let name: String
    public let hint: String?
    public let description: String?
    /// One of the Project's own skills (marked "This Project"); absent or `null` reads as false.
    public let project: Bool

    public init(name: String, hint: String? = nil, description: String? = nil, project: Bool = false) {
        (self.name, self.hint, self.description, self.project) = (name, hint, description, project)
    }

    private enum CodingKeys: String, CodingKey { case name, hint, description, project }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        hint = try c.decodeIfPresent(String.self, forKey: .hint)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        project = try c.decodeIfPresent(Bool.self, forKey: .project) ?? false
    }

    /// The most rows the list shows.
    public static let maxRows = 8

    /// The rows for the text box's `text`, as the web's `slash_commands_controller.js` picks them: only `/` and part of
    /// a name (`^/([\w:-]*)$`), compared in lower case; names that start with it first, then names that contain it.
    public static func matching(_ text: String, in commands: [ComposerCommand]) -> [ComposerCommand] {
        guard text.wholeMatch(of: /\/([\w:-]*)/) != nil else { return [] }
        let typed = text.dropFirst().lowercased()
        let starts = commands.filter { $0.name.lowercased().hasPrefix(typed) }
        let contains = commands.filter { !$0.name.lowercased().hasPrefix(typed) && $0.name.lowercased().contains(typed) }
        return Array((starts + contains).prefix(maxRows))
    }

    /// The text box after a tap: the name and a space for its arguments, which closes the list.
    public var filled: String { "/\(name) " }
}

/// `sent`, when the page's POST ends (or at once, when its validity check fails).
public struct ComposerSent: Decodable, Sendable {
    public let ok: Bool
}

/// The reply to `connect` on each Send tap.
public struct ComposerSend: Encodable, Sendable {
    public let text: String
    public let images: [ComposerImage]

    public init(text: String, images: [ComposerImage] = []) { (self.text, self.images) = (text, images) }
}

/// One photo of a send, as the page's `compose` puts it into its file input: always a JPEG, `data` in base64
/// (JSONEncoder's default for `Data`).
public struct ComposerImage: Encodable, Equatable, Sendable {
    public let name: String
    public let type: String
    public let data: Data

    /// The `number`th photo of a send (from 1), `photo-<number>.jpg`.
    public init(jpeg: Data, number: Int) {
        (name, type, data) = ("photo-\(number).jpg", "image/jpeg", jpeg)
    }

    /// The long side of a photo as sent, at most.
    public static let maxSide = 2048.0

    /// The pixel size a photo is sent at: its long side at most `maxSide`, never scaled up (spec NV-19).
    public static func scaledSize(width: Double, height: Double, maxSide: Double = maxSide) -> (width: Int, height: Int) {
        let factor = min(1, maxSide / max(width, height, 1))
        return (max(1, Int((width * factor).rounded())), max(1, Int((height * factor).rounded())))
    }
}

/// The photos attached in the Composer, in the order picked; each is loading until its JPEG is in. They last while
/// the Composer is on screen (a draft keeps only its text).
public struct ComposerPhotos: Equatable, Sendable {
    /// The server's limit per message (the Command Center's `SessionChatsController`).
    public static let limit = 5

    public private(set) var ids: [UUID] = []
    private var jpegs: [UUID: Data] = [:]

    public init() {}

    public var isEmpty: Bool { ids.isEmpty }
    public var isLoading: Bool { ids.contains { jpegs[$0] == nil } }
    /// How many more the picker may offer.
    public var remaining: Int { max(0, Self.limit - ids.count) }

    /// Send: non-blank text or at least one photo, and no photo still loading.
    public func canSend(text: String) -> Bool {
        !isLoading && (!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !ids.isEmpty)
    }

    /// A picked photo, loading; nil when the limit is reached.
    public mutating func add() -> UUID? {
        guard remaining > 0 else { return nil }
        let id = UUID()
        ids.append(id)
        return id
    }

    /// A photo's JPEG is in; nil when it couldn't be loaded, which drops it. A photo removed meanwhile stays gone.
    public mutating func loaded(_ id: UUID, jpeg: Data?) {
        guard ids.contains(id) else { return }
        if let jpeg { jpegs[id] = jpeg } else { remove(id) }
    }

    public mutating func remove(_ id: UUID) {
        ids.removeAll { $0 == id }
        jpegs[id] = nil
    }

    /// The loaded photos as a send carries them, `photo-1.jpg` onwards.
    public var images: [ComposerImage] {
        ids.compactMap { jpegs[$0] }.enumerated().map { ComposerImage(jpeg: $1, number: $0 + 1) }
    }
}

/// One Send as `sent` answers it: Send is greyed out from the tap to `sent`, and the text and photos that went out
/// are cleared only when neither changed in between, so text typed or a photo added meanwhile stays (as the web text
/// box does). A new page (`connect`) starts a fresh one.
public struct ComposerSending: Sendable {
    private var pending: (text: String, photos: [UUID])?

    public init() {}

    public var isSending: Bool { pending != nil }

    public mutating func send(_ text: String, photos: [UUID]) { pending = (text, photos) }

    /// Ends the send; true when the Composer's `current` text and `photos` are what went out and the Session got it.
    public mutating func sent(ok: Bool, current: String, photos: [UUID]) -> Bool {
        defer { pending = nil }
        return ok && current == pending?.text && photos == pending?.photos
    }
}

/// `edit`, from the page: the Send Queue's Edit took a queued send back. Its text goes after the box's, a new line
/// between, as the web text box takes it (the Command Center's `send_queue_controller.js`).
public struct ComposerEdit: Decodable, Sendable {
    public let text: String

    public init(text: String) { self.text = text }

    public func appended(to current: String) -> String {
        [current, text].filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

/// The Composer across page loads: the Session it shows, its photos and its send.
public struct ComposerState: Sendable {
    public private(set) var sessionId: String?
    public private(set) var commands: [ComposerCommand] = []
    public var sending = ComposerSending()
    public var photos = ComposerPhotos()

    public init() {}

    /// A page load: a send the old page didn't answer is over. Returns the text to show: the draft for a new
    /// Session, the box's `current` text on a reload of the same one. Another Session drops the photos.
    public mutating func connect(_ data: ComposerConnect, current: String, drafts: ComposerDrafts) -> String {
        sending = ComposerSending()
        commands = data.commands
        guard sessionId != data.sessionId else { return current }
        sessionId = data.sessionId
        photos = ComposerPhotos()
        return drafts[data.sessionId]
    }
}

/// The Composer's draft per Session, on the device until it is sent.
public struct ComposerDrafts: @unchecked Sendable {
    private let defaults: UserDefaults

    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    public subscript(sessionId: String) -> String {
        get { defaults.string(forKey: "composerDraft.\(sessionId)") ?? "" }
        nonmutating set {
            if newValue.isEmpty { defaults.removeObject(forKey: "composerDraft.\(sessionId)") }
            else { defaults.set(newValue, forKey: "composerDraft.\(sessionId)") }
        }
    }
}

// The `jump-menu` component: the Jump Menu (GLOSSARY) on the dashboard, the Command Center's `bridge--jump-menu`
// (spec native-controls.md NV-23…27, after Hotwire Native's demo `overflow-menu`).

/// `connect`, as the page loads and again whenever its list changes: every Project card, in the dashboard's order.
public struct JumpMenuConnect: Decodable, Equatable, Sendable {
    public let items: [Item]

    public struct Item: Equatable, Sendable {
        public let title: String
        /// The DOM id of the card to jump to, which the reply names.
        public let id: String

        public init(title: String, id: String) { (self.title, self.id) = (title, id) }
    }

    public init(items: [Item]) { self.items = items }

    private enum CodingKeys: String, CodingKey { case items }

    /// Lenient (NV-25): an item without a non-empty `title` and `id` is left out; a missing or malformed list is none.
    public init(from decoder: Decoder) throws {
        let entries = try? decoder.container(keyedBy: CodingKeys.self).decode([Entry].self, forKey: .items)
        items = (entries ?? []).compactMap(\.item)
    }

    /// One entry as sent; never fails, so one bad entry leaves the others.
    private struct Entry: Decodable {
        let item: Item?

        private enum CodingKeys: String, CodingKey { case title, id }

        init(from decoder: Decoder) {
            let c = try? decoder.container(keyedBy: CodingKeys.self)
            guard let title = try? c?.decode(String.self, forKey: .title), let id = try? c?.decode(String.self, forKey: .id),
                  !title.isEmpty, !id.isEmpty else { item = nil; return }
            item = Item(title: title, id: id)
        }
    }
}

/// The Jump Menu's list: each `connect` replaces it, and the button shows only while it holds an item (NV-25).
public struct JumpMenu: Equatable, Sendable {
    public private(set) var items: [JumpMenuConnect.Item] = []

    public init() {}

    public var showsButton: Bool { !items.isEmpty }

    public mutating func connect(_ data: JumpMenuConnect) { items = data.items }
}

/// The reply to `connect` on each choice: the card's DOM id, which the page scrolls into view (NV-24).
public struct JumpMenuSelection: Encodable, Sendable {
    public let id: String

    public init(id: String) { self.id = id }
}
