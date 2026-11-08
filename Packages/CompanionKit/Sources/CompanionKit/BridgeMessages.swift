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
