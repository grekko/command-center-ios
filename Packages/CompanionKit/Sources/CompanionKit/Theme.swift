/// The Command Center's Theme (its GLOSSARY), as its `theme` cookie names it: picks the app's icon (a Theme Icon)
/// and whether the native bars are light or dark, so they match the page (spec SB-27, ADR 0007).
public enum Theme: String, CaseIterable, Sendable {
    case `default`, glass, linear, paper

    /// The cookie the Command Center's ThemesController sets in the web view.
    public static let cookieName = "theme"

    /// Like the Command Center: a missing or unknown value is Default.
    public init(cookie: String?) {
        self = cookie.flatMap(Self.init(rawValue:)) ?? .default
    }

    /// The alternate icon's name in the app's Info.plist; nil for the primary icon.
    public var iconName: String? {
        self == .default ? nil : "AppIcon-\(rawValue.capitalized)"
    }

    public enum Appearance: Sendable { case system, light, dark }

    /// Linear's page is dark and Paper's light whatever the iPhone's setting; the others follow it.
    public var appearance: Appearance {
        switch self {
        case .linear: .dark
        case .paper: .light
        case .default, .glass: .system
        }
    }

    public struct Steps: Equatable, Sendable {
        public let restyle: Bool
        public let setIcon: Bool

        public init(restyle: Bool, setIcon: Bool) {
            self.restyle = restyle
            self.setIcon = setIcon
        }
    }

    /// What reading this Theme from the cookie asks of the app: restyle when it differs from `current` (nil before
    /// the first read), set the icon whenever `actualIcon` isn't this Theme's, also when an earlier change is still
    /// owed because the app wasn't in front for it.
    public func follow(current: Theme?, actualIcon: String?) -> Steps {
        Steps(restyle: self != current, setIcon: actualIcon != iconName)
    }
}
