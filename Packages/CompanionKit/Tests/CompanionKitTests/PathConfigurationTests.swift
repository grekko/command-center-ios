import Foundation
import Testing

/// The bundled path configuration, matched the way Hotwire Native 1.3.1 does: path, `?` and query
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

    @Test func shortPopoversOpenHalfHeight() throws {
        for id in ["dashboard-settings", "quota", "improvement-numbers", "summary-0c9a7e2d-1f"] {
            #expect(try properties(for: "/popovers/\(id)") == halfSheet)
        }
    }

    @Test func projectSettingsChangeRequestsAndTaskOpenAsSheets() throws {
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

    @Test func aSearchStaysInItsSheet() throws {
        #expect(try properties(for: "/projects/1/history?q=foo")["context"] as? String == "modal")
        #expect(try properties(for: "/projects/1/history")["context"] as? String == "modal")
        #expect(try properties(for: "/projects/1/historyx")["context"] as? String == "default")
    }

    @Test func queryStringsKeepEveryAnchoredRule() throws {
        #expect(try properties(for: "/")["presentation"] as? String == "clear_all")
        #expect(try properties(for: "/projects/1")["presentation"] == nil)
        #expect(try properties(for: "/popovers/quota?x=1")["modal_style"] as? String == "medium")
        #expect(try properties(for: "/popovers/popover_proposal_1")["modal_style"] == nil)
        #expect(try properties(for: "/projects/1/tasks/new?from=card")["modal_style"] as? String == "medium")
    }
}
