import Foundation

// Message data of the app's two bridge components, in the shapes of Hotwire Native's demo app
// (`form` and `menu`, hotwire-native-ios Demo/Bridge and hotwire-native-demo's bridge controllers), which the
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
// (its docs/plans/native-session-chat.md, "The Composer contract").

/// `connect`, once per page load: show the Composer for this Session.
public struct ComposerConnect: Decodable, Equatable, Sendable {
    public let sessionId: String
    public let placeholder: String

    public init(sessionId: String, placeholder: String) {
        (self.sessionId, self.placeholder) = (sessionId, placeholder)
    }
}

/// `sent`, when the page's POST ends (or at once, when its validity check fails).
public struct ComposerSent: Decodable, Sendable {
    public let ok: Bool
}

/// The reply to `connect` on each Send tap.
public struct ComposerSend: Encodable, Sendable {
    public let text: String
    /// Always empty until the photo button (stage 3: `[{ name, type, data }]`).
    public let images: [String] = []

    public init(text: String) { self.text = text }
}

/// One Send as `sent` answers it: Send is greyed out from the tap to `sent`, and only the text that went out is
/// cleared, so text typed in between stays (as the web text box does). A new page (`connect`) starts a fresh one.
public struct ComposerSending: Sendable {
    private var sentText: String?

    public init() {}

    public var isSending: Bool { sentText != nil }

    public mutating func send(_ text: String) { sentText = text }

    /// Ends the send; true when the Composer's `current` text is what went out and the Session got it.
    public mutating func sent(ok: Bool, current: String) -> Bool {
        defer { sentText = nil }
        return ok && current == sentText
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

/// The Composer across page loads: the Session it shows and its send.
public struct ComposerState: Sendable {
    public private(set) var sessionId: String?
    public var sending = ComposerSending()

    public init() {}

    /// A page load: a send the old page didn't answer is over. Returns the text to show: the draft for a new
    /// Session, the box's `current` text on a reload of the same one.
    public mutating func connect(_ data: ComposerConnect, current: String, drafts: ComposerDrafts) -> String {
        sending = ComposerSending()
        guard sessionId != data.sessionId else { return current }
        sessionId = data.sessionId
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
