import CompanionKit
import Foundation
import Testing

@Suite("Native API (SB-7, SB-8, NC-2, NC-3, DP-3)")
struct NativeAPITests {
    let api = NativeAPI(base: base)

    func json(_ request: URLRequest) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as! [String: Any]
    }

    @Test func deviceWithoutPushToStart() throws {
        let request = api.registerDevice(apnsToken: Data([0x0a, 0xff]), environment: .production)
        #expect(request.url?.absoluteString == "https://cc.grekko.de/native/devices")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        let body = try json(request)
        #expect(body["apns_token"] as? String == "0aff")
        #expect(body["environment"] as? String == "production")
        #expect(body.keys.contains("push_to_start_token") == false)
        #expect(body["live_activity_ids"] as? [String] == [])
    }

    /// NC-17: the Cards running on this iPhone, so the Command Center can drop one iOS ended without telling it.
    @Test func deviceWithRunningCards() throws {
        let body = try json(api.registerDevice(apnsToken: Data([1]), environment: .production, liveActivityIDs: ["A-1"]))
        #expect(body["live_activity_ids"] as? [String] == ["A-1"])
    }

    @Test func deviceWithPushToStart() throws {
        let body = try json(api.registerDevice(apnsToken: Data([1]), environment: .sandbox, pushToStartToken: Data([0xab, 0x01])))
        #expect(body["environment"] as? String == "sandbox")
        #expect(body["push_to_start_token"] as? String == "ab01")
    }

    @Test func liveActivity() throws {
        let request = api.registerLiveActivity(activityID: "A-1", pushToken: Data([0xde, 0xad]))
        #expect(request.url?.path == "/native/live_activities")
        let body = try json(request)
        #expect(body["activity_id"] as? String == "A-1")
        #expect(body["push_token"] as? String == "dead")
    }

    @Test func dismiss() throws {
        let request = api.dismissProposal(id: 459)
        #expect(request.url?.absoluteString == "https://cc.grekko.de/native/proposals/459/dismiss")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        // The server answers 415 without a JSON content type, even for an empty body.
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(try json(request).isEmpty)
    }

    @Test func approve() throws {
        let request = api.approveProposal(id: 459)
        #expect(request.url?.absoluteString == "https://cc.grekko.de/native/proposals/459/approve")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(try json(request).isEmpty)
    }

    @Test func approveAPermissionPromptFromTheCard() throws {
        let id = "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f"
        let approval = try #require(NeedsYouState.Approval(kind: "permission_prompt", id: id.uppercased(), digest: "ab12"))
        let request = api.approve(approval)
        #expect(request.url?.absoluteString == "https://cc.grekko.de/native/sessions/\(id)/approve")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(try json(request) as? [String: String] == ["digest": "ab12"])
    }

    @Test func approveACommandRequestFromTheCard() throws {
        let request = api.approve(try #require(NeedsYouState.Approval(kind: "command_request", id: "7", digest: "cd34")))
        #expect(request.url?.absoluteString == "https://cc.grekko.de/native/command_requests/7/approve")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(try json(request) as? [String: String] == ["digest": "cd34"])
    }

    /// The id goes into the path, so a bad push can't aim the Approve at another endpoint.
    @Test func approveOnlyForAWellFormedID() {
        for (kind, id) in [("permission_prompt", "../proposals/1"), ("permission_prompt", ""), ("permission_prompt", "7"),
                           ("command_request", "../proposals/1"), ("command_request", "0"), ("command_request", "-1"),
                           ("command_request", "1/../2"), ("command_request", "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f"),
                           ("proposal", "1")] {
            #expect(NeedsYouState.Approval(kind: kind, id: id, digest: "ab12") == nil, "\(kind) \(id)")
        }
    }

    @Test func decisionOnAnAlreadyDecidedProposalIsDone() {
        for action in ["dismiss", "approve"] {
            #expect(api.classifyDecision(response(409, "https://cc.grekko.de/native/proposals/1/\(action)")) == .alreadyDecided)
            #expect(api.classifyDecision(response(404, "https://cc.grekko.de/native/proposals/1/\(action)")) == .failed(404))
        }
        #expect(api.classifyDecision(response(204, type: nil)) == .ok)
        #expect(api.classify(response(409)) == .failed(409))
    }

    @Test func proposalIDFromPayload() throws {
        #expect(NativeAPI.proposalID(userInfo: try payload("proposal")) == 459)
        #expect(NativeAPI.proposalID(userInfo: ["proposal_id": "12"]) == 12)
        #expect(NativeAPI.proposalID(userInfo: ["proposal_id": "x"]) == nil)
        #expect(NativeAPI.proposalID(userInfo: [:]) == nil)
    }

    func response(_ status: Int, _ url: String = "https://cc.grekko.de/native/devices", type: String? = "application/json") -> HTTPURLResponse {
        HTTPURLResponse(url: URL(string: url)!, statusCode: status, httpVersion: nil,
                        headerFields: type.map { ["Content-Type": $0] } ?? [:])!
    }

    @Test func jsonSuccess() {
        #expect(api.classify(response(200, type: "application/json; charset=utf-8")) == .ok)
        #expect(api.classify(response(201)) == .ok)
    }

    @Test func emptySuccess() {
        #expect(api.classify(response(204, type: nil)) == .ok)
    }

    @Test func redirectNeedsLogin() {
        #expect(api.classify(response(302, type: "text/html")) == .needsLogin)
        #expect(api.classify(response(200, "https://grekko.cloudflareaccess.com/cdn-cgi/access/login/cc.grekko.de", type: "application/json")) == .needsLogin)
    }

    @Test func htmlSuccessNeedsLogin() {
        #expect(api.classify(response(200, type: "text/html; charset=UTF-8")) == .needsLogin)
        #expect(api.classify(response(401, type: "text/html")) == .needsLogin)
        #expect(api.classify(response(403, type: "text/html")) == .needsLogin)
    }

    @Test func serverErrorFails() {
        #expect(api.classify(response(500)) == .failed(500))
        #expect(api.classify(response(422)) == .failed(422))
        #expect(api.classify(response(404)) == .failed(404))
        #expect(api.classify(nil) == .failed(nil))
    }
}
