import Foundation
import Testing

/// The bundled path configuration, matched the way Hotwire Native 1.3.2 does: path, `?` and query
/// (`matchQueryStrings` is on by default), every rule whose regex is found anywhere, later rules winning.
@Suite("Path configuration (SB-13 to SB-19)")
struct PathConfigurationTests {
    func properties(for pathAndQuery: String) throws -> [String: AnyHashable] {
        let rules = try JSONSerialization.jsonObject(with: Data(contentsOf: repoFile("App/path-configuration.json"))) as! [String: Any]
        var merged: [String: AnyHashable] = [:]
        for rule in rules["rules"] as! [[String: Any]] {
            let hit = try (rule["patterns"] as! [String]).contains {
                try NSRegularExpression(pattern: $0).numberOfMatches(in: pathAndQuery, range: NSRange(pathAndQuery.startIndex..., in: pathAndQuery)) > 0
            }
            if hit { merged.merge(rule["properties"] as! [String: AnyHashable]) { _, new in new } }
        }
        return merged
    }

    let sheet: [String: AnyHashable] = ["context": "modal", "pull_to_refresh_enabled": false]
    let halfSheet: [String: AnyHashable] = ["context": "modal", "pull_to_refresh_enabled": false, "modal_style": "medium"]

    @Test func popoversOpenAsSheets() throws {
        #expect(try properties(for: "/popovers/popover_proposal_459") == sheet)
        #expect(try properties(for: "/popovers/popover_lesson_12") == sheet)
    }

    @Test func projectSettingsChangeRequestsAndTaskOpenAsSheets() throws {
        #expect(try properties(for: "/projects/12") == sheet)
        #expect(try properties(for: "/projects/12/history") == sheet)
        #expect(try properties(for: "/projects/12/tasks/new") == halfSheet)
    }

    @Test func onlyConsumptionReplacesItselfOnAQuery() throws {
        #expect(try properties(for: "/consumption")["query_string_presentation"] == AnyHashable("replace"))
        #expect(try properties(for: "/consumption?range=30d")["query_string_presentation"] == AnyHashable("replace"))
        // A Popover opens off its page as `<same path>?popover=<id>` and is pushed (SB-32, SB-35).
        #expect(try properties(for: "/projects/1/backlog?popover=x")["query_string_presentation"] == nil)
        #expect(try properties(for: "/sessions/1/chat?popover=x")["query_string_presentation"] == nil)
    }

    @Test func otherPagesArePushed() throws {
        #expect(try properties(for: "/projects/12/tasks")["context"] == AnyHashable("default"))
        #expect(try properties(for: "/projects/12/other")["context"] == AnyHashable("default"))
        #expect(try properties(for: "/")["presentation"] == AnyHashable("clear_all"))
        #expect(try properties(for: "/")["context"] == AnyHashable("default"))
    }

    /// The Command Center's rule (its comment in the Command Center's app/controllers/native/path_configurations_controller.rb): an overscroll at the chat's top
    /// would reload it, and the Composer's swipe down dismisses the keyboard there.
    @Test func sessionChatIsPushedWithoutPullToRefresh() throws {
        let chat: [String: AnyHashable] = ["context": "default", "pull_to_refresh_enabled": false]
        #expect(try properties(for: "/sessions/0c9a7e2d/chat") == chat)
        #expect(try properties(for: "/sessions/0c9a7e2d/chat?from=push") == chat)
        #expect(try properties(for: "/sessions/0c9a7e2d/chat?popover=needs-you-list") == chat) // SB-35
        #expect(try properties(for: "/sessions/0c9a7e2d/chat/screen")["pull_to_refresh_enabled"] as? Bool == true)
    }

    @Test func aSearchStaysInItsSheet() throws {
        #expect(try properties(for: "/projects/1/history?q=foo")["context"] as? String == "modal")
        #expect(try properties(for: "/projects/1/history")["context"] as? String == "modal")
        #expect(try properties(for: "/projects/1/historyx")["context"] as? String == "default")
    }

    @Test func queryStringsKeepEveryAnchoredRule() throws {
        #expect(try properties(for: "/")["presentation"] as? String == "clear_all")
        #expect(try properties(for: "/projects/1")["presentation"] == nil)
        #expect(try properties(for: "/popovers/popover_proposal_1")["modal_style"] == nil)
        #expect(try properties(for: "/projects/1/tasks/new?from=card")["modal_style"] as? String == "medium")
    }

    /// SB-28, SB-32, SB-33: a Popover off the dashboard is a pushed page. A Change Request's stays in the Change
    /// Requests sheet (its `/history` rule); the Backlog's and the Proposal Page match only `.*`, so they sit on the main stack.
    @Test func popoverPagesAreWhereTheSpecSaysTheyAre() throws {
        #expect(try properties(for: "/projects/1/history?popover=popover_change_request_5")["context"] as? String == "modal")
        #expect(try properties(for: "/projects/1/backlog")["context"] as? String == "default")
        #expect(try properties(for: "/projects/1/backlog?popover=popover_work_item_3")["context"] as? String == "default")
        #expect(try properties(for: "/proposals/7?from=abc")["context"] as? String == "default")
    }
}
