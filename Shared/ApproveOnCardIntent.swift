import AppIntents
import CompanionKit

/// The Needs-you Card's Approve (spec NC-11…14, ADR 0006): approves the top entry, a Command Request or a Session's
/// permission prompt. Compiled into the app and the Card, so iOS runs `perform` in the app's process, where the Access cookie lives.
struct ApproveOnCardIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Approve"
    static let isDiscoverable = false
    /// A locked iPhone asks for Face ID or the passcode first, as the Push Action's Approve does (PA-2).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Kind") var kind: String
    @Parameter(title: "ID") var id: String
    @Parameter(title: "Digest") var digest: String
    /// For the "didn't go through" notice: the Card's text and the page it opens.
    @Parameter(title: "Text") var text: String
    @Parameter(title: "Path") var path: String

    init() {}

    init(_ approval: NeedsYouState.Approval, text: String, path: String?) {
        kind = approval.kind.rawValue
        id = approval.id
        digest = approval.digest
        self.text = text
        self.path = path ?? "/"
    }

    func perform() async throws -> some IntentResult {
        await CardApprove.run(NeedsYouState.Approval(kind: kind, id: id, digest: digest), text: text, path: path)
        return .result()
    }
}
