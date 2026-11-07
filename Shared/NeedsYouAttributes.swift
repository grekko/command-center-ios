import ActivityKit
import CompanionKit

/// The Needs-you Card's Live Activity. The Command Center starts it by push-to-start with
/// `attributes-type` "NeedsYouAttributes", so this type name is part of the contract (spec NC-1).
/// No static fields: everything the Card shows is content state.
struct NeedsYouAttributes: ActivityAttributes {
    typealias ContentState = NeedsYouState
}
