import CompanionKit
import Testing

@Suite("Tab Bar (TB-3, TB-7)")
struct TabAreaTests {
    @Test func tabsInOrderWithTheirRoots() {
        #expect(TabArea.allCases == [.projects, .chats, .settings])
        #expect(TabArea.allCases.map(\.rootPath) == ["/", "/chats", "/settings"])
    }

    @Test(arguments: [
        ("/", TabArea.projects), ("/chats", .chats), ("/settings", .settings),
        ("/chats?x=1", .chats), ("/?alert=1", .projects), ("/settings/", .settings),
        ("", .projects), // the bare base URL, where the Projects tab starts
    ])
    func rootPathsAreTabRoots(path: String, tab: TabArea) {
        #expect(TabArea.root(of: path) == tab)
    }

    @Test(arguments: ["/sessions/1/chat", "/projects/1", "/chatsx", "/log", "/popovers/dashboard-settings"])
    func otherPathsAreNoRoot(path: String) {
        #expect(TabArea.root(of: path) == nil)
    }

    @Test(arguments: [
        ("/", TabArea.projects), ("/projects/1/tasks/new", .projects), ("/popovers/popover_proposal_3", .projects),
        ("/proposals/459?from=1", .projects), ("/popovers/dashboard-settings", .projects),
        ("/chats", .chats), ("/sessions/1/chat", .chats), ("/sessions/abc/chat?popover=needs-you-list", .chats),
        ("/sessions/1/screen", .chats),
        ("/settings", .settings), ("/log", .settings), ("/log?level=error#end", .settings), ("/map", .settings),
    ])
    func entryPointsOpenInTheirArea(path: String, tab: TabArea) {
        #expect(TabArea(path: path) == tab)
    }
}
