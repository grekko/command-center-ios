import Foundation

/// The Command Center's Low Quota Mode as the page tells it: `nav.main` carries `data-low-quota="on"` while it is on
/// and no such attribute while off (spec tab-bar.md TB-21).
public enum LowQuota {
    /// The page script's `lowQuota`: the attribute's value, "" when `nav.main` has none, null when the page has no
    /// `nav.main`. Nil when the page says nothing (no `nav.main`): the state stays as it was.
    public static func isOn(message: Any) -> Bool? {
        guard let value = (message as? [String: Any])?["lowQuota"] as? String else { return nil }
        return value == "on"
    }
}
