import CompanionKit
import Foundation
import Testing

let base = URL(string: "https://cc.grekko.de")!

/// The payload files in docs/spec/payloads, which also feed `xcrun simctl push`.
func payload(_ name: String) throws -> [AnyHashable: Any] {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "docs/spec/payloads/\(name).apns")
    return try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [AnyHashable: Any]
}

@Suite("App Push target (AP-1…4, NC-6)")
struct PushTargetTests {
    @Test func pathOpensThePage() throws {
        #expect(PushTarget(userInfo: try payload("page")) == .page("/projects/1"))
    }

    @Test func urlOpensOutside() throws {
        #expect(PushTarget(userInfo: try payload("waiting-session"))
            == .external(URL(string: "https://claude.ai/code/session_01AGebGUNykG9xU2q4xJJM5n")!))
    }

    @Test func foreignPathOpensTheDashboard() throws {
        #expect(PushTarget(userInfo: try payload("foreign-path")) == .dashboard)
    }

    @Test func pathWinsOverURL() {
        #expect(PushTarget(userInfo: ["path": "/projects/2", "url": "https://claude.ai/x"]) == .page("/projects/2"))
    }

    @Test(arguments: ["//example.com", "https://example.com/", "projects/1", "", "/\\example.com", "javascript:alert(1)", " /x"])
    func invalidPathsAreRefused(path: String) {
        #expect(PushTarget.validPath(path) == nil)
        #expect(PushTarget(userInfo: ["path": path]) == .dashboard)
    }

    @Test(arguments: ["http://claude.ai/x", "javascript:alert(1)", "file:///etc/passwd", "claude.ai/x"])
    func nonHTTPSURLsAreRefused(url: String) {
        #expect(PushTarget(userInfo: ["url": url]) == .dashboard)
    }

    @Test func nothingOpensTheDashboard() {
        #expect(PushTarget(userInfo: [:]) == .dashboard)
    }

    @Test func pageURLKeepsTheQuery() {
        #expect(PushTarget.page("/projects/1?tab=history").url(base: base).absoluteString
            == "https://cc.grekko.de/projects/1?tab=history")
        #expect(PushTarget.dashboard.url(base: base).absoluteString == "https://cc.grekko.de/")
    }

    @Test func cardPath() {
        #expect(PushTarget(path: "/projects/3") == .page("/projects/3"))
        #expect(PushTarget(path: nil) == .dashboard)
        #expect(PushTarget(path: "//x") == .dashboard)
    }

    @Test func cardDeepLinkRoundTrips() {
        let link = PushTarget.page("/projects/3?a=b").deepLink
        #expect(PushTarget(deepLink: link) == .page("/projects/3?a=b"))
        #expect(PushTarget(deepLink: URL(string: "cc-ios://open?path=//evil")!) == .dashboard)
        #expect(PushTarget(deepLink: URL(string: "https://cc.grekko.de/x")!) == nil)
    }
}

@Suite("Where links open (SB-5)")
struct LinkPolicyTests {
    @Test func ownPagesStayInTheApp() {
        #expect(LinkPolicy.destination(of: URL(string: "https://cc.grekko.de/projects/1")!, base: base) == .app)
    }

    @Test func accessLoginGoesToTheLoginView() {
        #expect(LinkPolicy.destination(of: URL(string: "https://grekko.cloudflareaccess.com/cdn-cgi/access/login/cc.grekko.de")!, base: base) == .accessLogin)
        #expect(LinkPolicy.destination(of: URL(string: "https://cc.grekko.de/cdn-cgi/access/authorized?code=x")!, base: base) == .accessLogin)
        #expect(LinkPolicy.destination(of: URL(string: "http://grekko.cloudflareaccess.com/x")!, base: base) == .external)
    }

    @Test func otherHostsLeave() {
        #expect(LinkPolicy.destination(of: URL(string: "https://claude.ai/code/session_x")!, base: base) == .external)
        #expect(LinkPolicy.destination(of: URL(string: "https://github.com/grekko")!, base: base) == .external)
        #expect(LinkPolicy.destination(of: URL(string: "https://cc.grekko.de.example.com/")!, base: base) == .external)
        #expect(LinkPolicy.destination(of: URL(string: "http://cc.grekko.de/")!, base: base) == .external)
    }

    @Test func localStubIsTheApp() {
        let stub = URL(string: "http://localhost:4567")!
        #expect(LinkPolicy.destination(of: URL(string: "http://localhost:4567/projects/1")!, base: stub) == .app)
        #expect(LinkPolicy.destination(of: URL(string: "http://localhost:3000/")!, base: stub) == .external)
        let fakeAccess = URL(string: "http://127.0.0.1:4567")!
        #expect(LinkPolicy.destination(of: URL(string: "http://127.0.0.1:4567/login")!, base: stub, access: fakeAccess) == .accessLogin)
    }
}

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

@Suite("Needs-you Card content state (NC-1)")
struct NeedsYouStateTests {
    @Test func decodesTheContractJSON() throws {
        let json = #"{"count": 3, "top_title": "Command Center iOS · asks you", "top_body": "Which one?", "top_path": "/projects/12"}"#
        let state = try JSONDecoder().decode(NeedsYouState.self, from: Data(json.utf8))
        #expect(state == NeedsYouState(count: 3, topTitle: "Command Center iOS · asks you", topBody: "Which one?", topPath: "/projects/12"))
    }

    /// What the production Command Center sends today (`NeedsYouCard.content_state` with `card_approve` off, and its end
    /// payload): exactly these keys, no `top_approve`.
    @Test func decodesTheServersStartAndEndContentStates() throws {
        let start = #"{"count":2,"top_title":"Command Center iOS · waits for you","top_body":"Bash: git push","top_path":"/"}"#
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(start.utf8))
            == NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you", topBody: "Bash: git push", topPath: "/"))
        let end = #"{"count":0,"top_title":"","top_body":"","top_path":"/"}"#
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(end.utf8)) == NeedsYouState(count: 0, topTitle: "", topBody: "", topPath: "/"))
    }

    @Test func decodesThePayloadFile() throws {
        let aps = try payload("card-update")["aps"] as! [String: Any]
        let data = try JSONSerialization.data(withJSONObject: aps["content-state"]!)
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: data).count == 3)
    }

    @Test func encodesWithContractKeys() throws {
        let data = try JSONEncoder().encode(NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/"))
        let keys = Set((try JSONSerialization.jsonObject(with: data) as! [String: Any]).keys)
        #expect(keys == ["count", "top_title", "top_body", "top_path"])
        let withWhy = try JSONEncoder().encode(NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/", topWhy: "w"))
        #expect((try JSONSerialization.jsonObject(with: withWhy) as! [String: Any])["top_why"] as? String == "w")
    }

    @Test func toleratesMissingTopFields() throws {
        let state = try JSONDecoder().decode(NeedsYouState.self, from: Data(#"{"count": 0}"#.utf8))
        #expect(state.topTitle == "" && state.topBody == "" && state.topPath == nil && state.topApprove == nil)
    }

    /// NC-20: `top_why` is optional context; absent, empty or malformed, the rest of the Card still decodes.
    @Test func decodesTopWhy() throws {
        let json = #"{"count": 1, "top_title": "t", "top_body": "b", "top_path": "/", "top_why": "needed to add a permission rule"}"#
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(json.utf8))
            == NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/", topWhy: "needed to add a permission rule"))
    }

    @Test(arguments: ["", #", "top_why": """#, #", "top_why": 5"#, #", "top_why": null"#])
    func topWhyIsNilWhenMissingEmptyOrMalformed(why: String) throws {
        let json = #"{"count": 1, "top_title": "t", "top_body": "b", "top_path": "/""# + why + "}"
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(json.utf8))
            == NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/"))
    }

    func approval(_ json: String) throws -> NeedsYouState.Approval? {
        let state = try JSONDecoder().decode(NeedsYouState.self, from: Data((#"{"count": 1, "top_body": "Bash: git push", "top_approve": "# + json + "}").utf8))
        #expect(state.topBody == "Bash: git push")
        return state.topApprove
    }

    @Test func decodesAPermissionPrompt() throws {
        let id = "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f"
        #expect(try approval(#"{"kind": "permission_prompt", "id": "\#(id)", "digest": "ab12"}"#)
            == NeedsYouState.Approval(kind: "permission_prompt", id: id, digest: "ab12"))
    }

    @Test func decodesACommandRequestWithAnIntegerID() throws {
        let decoded = try #require(try approval(#"{"kind": "command_request", "id": 7, "digest": "cd34"}"#))
        #expect(decoded.kind == .commandRequest && decoded.id == "7" && decoded.digest == "cd34")
    }

    @Test func survivesTheCardsOwnEncoding() throws {
        let state = NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/", topWhy: "w",
                                  topApprove: NeedsYouState.Approval(kind: "command_request", id: "7", digest: "cd34"))
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: JSONEncoder().encode(state)) == state)
    }

    /// NC-19: the Card's own feedback after an Approve tap; the Command Center never sends it.
    @Test func approveStatusFollowsTheAnswer() {
        #expect(NeedsYouState.ApproveStatus(after: .ok) == .approved)
        #expect(NeedsYouState.ApproveStatus(after: .alreadyDecided) == .alreadyDecided)
        #expect(NeedsYouState.ApproveStatus(after: .needsLogin) == .failed)
        #expect(NeedsYouState.ApproveStatus(after: .failed(422)) == .failed)
        #expect(NeedsYouState.ApproveStatus(after: .failed(nil)) == .failed)
    }

    @Test func approveStatusSurvivesTheCardsOwnEncoding() throws {
        for status in [NeedsYouState.ApproveStatus.approving, .approved, .alreadyDecided, .failed] {
            var state = NeedsYouState(count: 1, topTitle: "t", topBody: "b", topPath: "/",
                                      topApprove: NeedsYouState.Approval(kind: "command_request", id: "7", digest: "cd34"))
            state.approveStatus = status
            #expect(try JSONDecoder().decode(NeedsYouState.self, from: JSONEncoder().encode(state)) == state)
        }
    }

    /// The Command Center stamps `aps.timestamp` in whole seconds when it pushes, after it took the Approve. The app's
    /// marks must be older than any such push, even one in the tap's own second, or iOS drops the push for the stale mark.
    @Test func approveStatusIsStampedBeforeTheTapsSecond() {
        let tap = Date(timeIntervalSince1970: 1_762_822_941.9) // 02:02:21.9 local
        let stamp = NeedsYouState.ApproveStatus.timestamp(tappedAt: tap)
        #expect(stamp == Date(timeIntervalSince1970: 1_762_822_940))
        #expect(stamp < Date(timeIntervalSince1970: (tap.timeIntervalSince1970).rounded(.down))) // a push sent the same second
        #expect(NeedsYouState.ApproveStatus.timestamp(tappedAt: Date(timeIntervalSince1970: 1_762_822_941)) == Date(timeIntervalSince1970: 1_762_822_940))
    }

    /// The server's next update has no status, so it replaces the local one; a garbled one never stops the Card.
    @Test func serverStateHasNoApproveStatus() throws {
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(#"{"count": 1}"#.utf8)).approveStatus == nil)
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(#"{"count": 1, "approve_status": "nope"}"#.utf8)).approveStatus == nil)
    }

    @Test func decodesTheApprovePayloadFiles() throws {
        for (name, kind) in [("card-approve", NeedsYouState.Approval.Kind.permissionPrompt), ("card-approve-command-request", .commandRequest)] {
            let aps = try payload(name)["aps"] as! [String: Any]
            let data = try JSONSerialization.data(withJSONObject: aps["content-state"]!)
            let state = try JSONDecoder().decode(NeedsYouState.self, from: data)
            #expect(state.topApprove?.kind == kind, "\(name)")
            #expect(state.topWhy != nil, "\(name)")
        }
    }

    /// An unknown or missing kind, the draft's `session_id` shape, or an id that doesn't fit its kind hides the button.
    @Test func hidesTheButtonForAnUnknownKind() throws {
        for json in [#"{"kind": "question", "id": "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", "digest": "ab12"}"#,
                     #"{"id": 7, "digest": "ab12"}"#,
                     #"{"session_id": "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", "digest": "ab12"}"#,
                     #"{"kind": "command_request", "id": "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", "digest": "ab12"}"#,
                     #"{"kind": "permission_prompt", "id": 7, "digest": "ab12"}"#,
                     #"{"kind": "command_request", "id": 7}"#] {
            #expect(try approval(json) == nil, "\(json)")
        }
    }

    @Test func ignoresAMalformedApproval() throws {
        let json = #"{"count": 1, "top_approve": "yes"}"#
        #expect(try JSONDecoder().decode(NeedsYouState.self, from: Data(json.utf8)).topApprove == nil)
    }
}

@Suite("Bundled path configuration (SB-13 to SB-16)")
struct BundledPathConfigurationTests {
    /// The bundled rules merged for a path, as Hotwire Native merges them: every matching rule, later ones winning.
    func properties(for path: String) throws -> [String: AnyHashable] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "App/path-configuration.json")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var merged: [String: AnyHashable] = [:]
        for rule in json["rules"] as! [[String: Any]] {
            let patterns = rule["patterns"] as! [String]
            guard patterns.contains(where: { path.range(of: $0, options: .regularExpression) != nil }) else { continue }
            merged.merge(rule["properties"] as! [String: AnyHashable]) { _, new in new }
        }
        return merged
    }

    let sheet: [String: AnyHashable] = ["context": "modal", "pull_to_refresh_enabled": false]
    let halfSheet: [String: AnyHashable] = ["context": "modal", "pull_to_refresh_enabled": false, "modal_style": "medium"]

    @Test func popoversOpenAsSheets() throws {
        #expect(try properties(for: "/popovers/popover_proposal_459") == sheet)
        #expect(try properties(for: "/popovers/popover_lesson_12") == sheet)
    }

    @Test func shortPopoversOpenHalfHeight() throws {
        for id in ["dashboard-settings", "quota", "improvement-numbers", "summary-0c9a7e2d-1f"] {
            #expect(try properties(for: "/popovers/\(id)") == halfSheet)
        }
    }

    @Test func projectSettingsWorkHistoryAndTaskOpenAsSheets() throws {
        #expect(try properties(for: "/projects/12") == sheet)
        #expect(try properties(for: "/projects/12/history") == sheet)
        #expect(try properties(for: "/projects/12/tasks/new") == halfSheet)
    }

    @Test func otherPagesArePushed() throws {
        #expect(try properties(for: "/projects/12/tasks")["context"] == AnyHashable("default"))
        #expect(try properties(for: "/projects/12/other")["context"] == AnyHashable("default"))
        #expect(try properties(for: "/")["presentation"] == AnyHashable("clear_all"))
        #expect(try properties(for: "/")["context"] == AnyHashable("default"))
    }
}

/// The bundled path configuration, matched the way Hotwire Native 1.3.1 does: path, `?` and query
/// (`matchQueryStrings` is on by default), every rule whose regex is found anywhere, later rules winning.
@Suite("Path configuration (SB-15, SB-16, SB-19)")
struct PathConfigurationTests {
    func properties(_ pathAndQuery: String) throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "App/path-configuration.json")
        let rules = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var merged: [String: Any] = [:]
        for rule in rules["rules"] as! [[String: Any]] {
            let hit = try (rule["patterns"] as! [String]).contains {
                try NSRegularExpression(pattern: $0).numberOfMatches(in: pathAndQuery, range: NSRange(pathAndQuery.startIndex..., in: pathAndQuery)) > 0
            }
            if hit { merged.merge(rule["properties"] as! [String: Any]) { _, new in new } }
        }
        return merged
    }

    @Test func aSearchStaysInItsSheet() throws {
        #expect(try properties("/projects/1/history?q=foo")["context"] as? String == "modal")
        #expect(try properties("/projects/1/history")["context"] as? String == "modal")
        #expect(try properties("/projects/1/historyx")["context"] as? String == "default")
    }

    @Test func queryStringsKeepEveryAnchoredRule() throws {
        #expect(try properties("/")["presentation"] as? String == "clear_all")
        #expect(try properties("/projects/1")["presentation"] == nil)
        #expect(try properties("/popovers/quota?x=1")["modal_style"] as? String == "medium")
        #expect(try properties("/popovers/popover_proposal_1")["modal_style"] == nil)
        #expect(try properties("/projects/1/tasks/new?from=card")["modal_style"] as? String == "medium")
    }
}
