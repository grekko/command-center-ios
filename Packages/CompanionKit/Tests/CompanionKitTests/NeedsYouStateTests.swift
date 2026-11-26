import CompanionKit
import Foundation
import Testing

@Suite("Needs-you Card content state (NC-1)")
struct NeedsYouStateTests {
    @Test func decodesTheContractJSON() throws {
        let json = #"{"count": 3, "top_title": "Command Center iOS · needs you", "top_body": "Worker proposer-38d5: Propose the next Improvement", "top_path": "/"}"#
        let state = try JSONDecoder().decode(NeedsYouState.self, from: Data(json.utf8))
        #expect(state == NeedsYouState(count: 3, topTitle: "Command Center iOS · needs you", topBody: "Worker proposer-38d5: Propose the next Improvement", topPath: "/"))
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
