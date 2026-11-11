import Foundation

/// The Command Center's `/native/*` endpoints (contract: docs/briefs/handoff-command-center-app-pushes.md).
/// Builds the requests and reads the answers; sending them, with the Access cookie, is the app's job.
public struct NativeAPI: Sendable {
    public enum Environment: String, Sendable { case sandbox, production }

    public enum Result: Equatable, Sendable {
        case ok
        /// The Access session is missing or expired: Access answered instead of the Command Center (SB-8).
        case needsLogin
        case failed(Int?)
        /// 409 on an Approve or Dismiss: already decided, or no longer waiting on that. Done, not a failure.
        case alreadyDecided

        /// Nothing left to do or tell: `.ok` or `.alreadyDecided`.
        public var isDone: Bool { self == .ok || self == .alreadyDecided }
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// `liveActivityIDs`: the Needs-you Cards running on this iPhone, so the Command Center drops one iOS ended (NC-17).
    public func registerDevice(apnsToken: Data, environment: Environment, pushToStartToken: Data? = nil,
                               liveActivityIDs: [String] = []) -> URLRequest {
        var body: [String: Any] = ["apns_token": apnsToken.hex, "environment": environment.rawValue, "live_activity_ids": liveActivityIDs]
        body["push_to_start_token"] = pushToStartToken?.hex
        return post("/native/devices", body)
    }

    public func registerLiveActivity(activityID: String, pushToken: Data) -> URLRequest {
        post("/native/live_activities", ["activity_id": activityID, "push_token": pushToken.hex])
    }

    public func dismissProposal(id: Int) -> URLRequest {
        post("/native/proposals/\(id)/dismiss", [:])
    }

    public func approveProposal(id: Int) -> URLRequest {
        post("/native/proposals/\(id)/approve", [:])
    }

    /// The Needs-you Card's Approve (spec NC-12): a Command Request, or "Yes" to a Session's permission prompt.
    /// `Approval` already checked that its id fits its kind, so it can't aim at another path.
    public func approve(_ approval: NeedsYouState.Approval) -> URLRequest {
        let collection = switch approval.kind {
        case .commandRequest: "command_requests"
        case .permissionPrompt: "sessions"
        }
        return post("/native/\(collection)/\(approval.id)/approve", ["digest": approval.digest])
    }

    /// An Approve or Dismiss answered 409 found it already decided, or no longer waiting on that: done, not a failure.
    public func classifyDecision(_ response: HTTPURLResponse?) -> Result {
        if response?.statusCode == 409, response?.url?.host() == base.host() { return .alreadyDecided }
        return classify(response)
    }

    public static func proposalID(userInfo: [AnyHashable: Any]) -> Int? {
        switch userInfo["proposal_id"] {
        case let id as Int: id
        case let id as String: Int(id)
        default: nil
        }
    }

    /// Success only when the Command Center itself answered 2xx with JSON or no content.
    /// A redirect, an answer from another host (Access's login page after a followed redirect),
    /// HTML, 401 or 403 all mean the Access session has to be renewed in the web view.
    public func classify(_ response: HTTPURLResponse?) -> Result {
        guard let response else { return .failed(nil) }
        if response.url?.host() != base.host() { return .needsLogin }
        let status = response.statusCode
        let isJSON = response.value(forHTTPHeaderField: "Content-Type")?.contains("json") ?? false
        switch status {
        case 204: return .ok
        case 200..<300: return isJSON ? .ok : .needsLogin
        case 300..<400, 401, 403: return isJSON ? .failed(status) : .needsLogin
        default: return .failed(status)
        }
    }

    /// Every POST is JSON, even an empty `{}`: the Command Center answers anything else with 415.
    private func post(_ path: String, _ body: [String: Any]) -> URLRequest {
        var request = URLRequest(url: URL(string: path, relativeTo: base)!.absoluteURL, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: .sortedKeys)
        return request
    }
}

extension Data {
    /// APNs tokens as lowercase hex, the form APNs providers send them in.
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}

/// Whether a web view cookie of `domain` goes with a request to `host`: the cookie's own host or a parent domain
/// (a leading dot ignored), never a lookalike that only ends in the same letters.
public func cookieMatches(domain: String, host: String) -> Bool {
    let domain = String(domain.trimmingPrefix("."))
    return host == domain || host.hasSuffix("." + domain)
}
