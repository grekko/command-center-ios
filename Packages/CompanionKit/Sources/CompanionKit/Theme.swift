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
}
