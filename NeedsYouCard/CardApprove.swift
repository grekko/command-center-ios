import CompanionKit

/// The Card's half of `ApproveOnCardIntent`: iOS runs the intent in the app (App/CardApprove.swift), never here.
enum CardApprove {
    static func run(_ approval: NeedsYouState.Approval?, text: String, path: String) async {}
}
