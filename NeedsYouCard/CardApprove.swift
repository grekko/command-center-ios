/// The Card's half of `ApproveOnCardIntent`: iOS runs the intent in the app (App/CardApprove.swift), never here.
enum CardApprove {
    static func run(sessionID: String, digest: String, text: String, path: String) async {}
}
