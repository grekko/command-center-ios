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

    @Test(arguments: [
        ("/chats", false, TabArea.projects, false, TabArea?.some(.chats)),
        ("/", true, .projects, false, nil), // `/`'s own clear_all in Projects
        ("/", true, .chats, false, .projects),
        ("/", false, .chats, false, .projects),
        ("/chats", false, .projects, true, nil), // a tab's own start: its stack is empty
        ("/", true, .projects, true, nil),
        ("/settings?x=1", false, .settings, false, .settings),
        ("/sessions/1/chat", false, .projects, false, nil),
        ("/log", false, .settings, false, nil),
    ])
    func rootLinksSwitchTabs(path: String, clearAll: Bool, from: TabArea, stackEmpty: Bool, target: TabArea?) {
        #expect(TabArea.switchTarget(path: path, clearAll: clearAll, from: from, stackEmpty: stackEmpty) == target)
    }
}
