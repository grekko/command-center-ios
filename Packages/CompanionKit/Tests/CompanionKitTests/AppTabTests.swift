import Foundation
import Testing
@testable import CompanionKit

private let webBase = URL(string: "https://cc.grekko.de")!
private let initial = AppTab.initial
private let paths = ["/epics", "/needs_you", "/", "/chats", "/settings"]
/// The Tab Bar as the website listed it before Epics: the stand-in for any list of tabs the logic must handle.
private let tabs = [AppTab(path: "/needs_you", title: "Needs you"), AppTab(path: "/", title: "Projects"),
                    AppTab(path: "/chats", title: "Chats"), AppTab(path: "/consumption", title: "Consumption"),
                    AppTab(path: "/settings", title: "Settings")]

private func message(_ links: [(String, String)]) -> [String: Any] {
    ["tabs": links.map { ["title": $0.0, "href": $0.1] }]
}

struct AppTabTests {
    @Test func aTabsFirstPageShowsTheTabsNameAndEveryOtherPageItsOwnTitle() {
        #expect(AppTab.barTitle(isTabRoot: true, tabTitle: "Projects", pageTitle: "(3) CC", current: nil) == "Projects")
        #expect(AppTab.barTitle(isTabRoot: true, tabTitle: "Projects", pageTitle: nil, current: nil) == "Projects")
        // A pushed page, a sheet, or a pushed page whose path is a tab root (the caller says it is no tab's first page).
        #expect(AppTab.barTitle(isTabRoot: false, tabTitle: nil, pageTitle: "Orchestrator", current: "Chats") == "Orchestrator")
        #expect(AppTab.barTitle(isTabRoot: false, tabTitle: "Projects", pageTitle: "(3) CC", current: nil) == "(3) CC")
    }

    @Test func anEmptyPageTitleOnAPushedPageKeepsTheCurrentTitle() {
        #expect(AppTab.barTitle(isTabRoot: false, tabTitle: nil, pageTitle: "", current: "Log") == "Log")
        #expect(AppTab.barTitle(isTabRoot: false, tabTitle: nil, pageTitle: nil, current: nil) == nil)
    }

    @Test func everyKnownTabHasItsOwnSymbol() {
        #expect(initial.map(\.symbol) == ["flag", "bell.badge", "folder", "bubble.left.and.bubble.right", "gearshape"])
        #expect(AppTab(path: "/x", title: "X").symbol == "doc.text")
    }

    @Test func startsWithTheFiveTabs() {
        #expect(initial.map(\.path) == paths)
        #expect(initial.map(\.title) == ["Epics", "Needs you", "Projects", "Chats", "Settings"])
    }

    @Test func opensOnNeedsYouWhereverTheWebListsIt() {
        #expect(tabs.startTab?.path == "/needs_you")
        #expect([tabs[1], tabs[0]].startTab?.path == "/needs_you")
        #expect(initial.startTab?.path == "/needs_you")
        let without = [AppTab(path: "/epics", title: "Epics"), AppTab(path: "/", title: "Projects")]
        #expect(without.startTab?.path == "/epics")
        #expect([AppTab]().startTab == nil)
    }

    @Test func readsTheTopNavigationInOrder() {
        let list = AppTab.list(message: message([(" Needs you ", "https://cc.grekko.de/needs_you"),
                                                 ("Projects", "https://cc.grekko.de/"),
                                                 ("Vitals", "https://cc.grekko.de/vitals?x=1")]), base: webBase)
        #expect(list == [AppTab(path: "/needs_you", title: "Needs you"), AppTab(path: "/", title: "Projects"),
                         AppTab(path: "/vitals", title: "Vitals")])
    }

    @Test func dropsForeignBlankAndRepeatedLinks() {
        let list = AppTab.list(message: message([("GitHub", "https://github.com/x"), (" ", "https://cc.grekko.de/a"),
                                                 ("Host", "https://cc.grekko.de//evil.com"),
                                                 ("Chats", "https://cc.grekko.de/chats"),
                                                 ("Again", "https://cc.grekko.de/chats?y=1")]), base: webBase)
        #expect(list == [AppTab(path: "/chats", title: "Chats")])
    }

    @Test func dropsATrailingSlashButNotTheRootItself() {
        let list = AppTab.list(message: message([("Projects", "https://cc.grekko.de/"), ("Log", "https://cc.grekko.de/log/"),
                                                 ("Again", "https://cc.grekko.de/log")]), base: webBase)
        #expect(list?.map(\.path) == ["/", "/log"])
    }

    @Test func aPageWithoutTheNavigationChangesNothing() {
        #expect(AppTab.list(message: message([]), base: webBase) == nil)
        #expect(AppTab.list(message: "nonsense", base: webBase) == nil)
    }

    @Test func storesTheList() {
        let defaults = UserDefaults(suiteName: "AppTabTests")!
        defaults.removePersistentDomain(forName: "AppTabTests")
        #expect(AppTab.stored(in: defaults) == initial)
        AppTab.store([AppTab(path: "/x", title: "X")], in: defaults)
        #expect(AppTab.stored(in: defaults) == [AppTab(path: "/x", title: "X")])
        AppTab.store([], in: defaults)
        #expect(AppTab.stored(in: defaults) == initial)
    }

    @Test func theRootTabStartsAtTheBareBaseURL() {
        // `/` matches the `clear_all` rule, which shows nothing on an empty stack.
        #expect(tabs[1].url(base: webBase) == webBase)
        #expect(tabs[2].url(base: webBase).absoluteString == "https://cc.grekko.de/chats")
    }

    @Test(arguments: [("/", "/"), ("/chats", "/chats"), ("/settings", "/settings"), ("/needs_you", "/needs_you"),
                      ("/settings?a=1", "/settings"), ("/chats/", "/chats"), ("", "/")])
    func rootPathsAreTabRoots(path: String, tab: String) {
        #expect(tabs.root(of: path)?.path == tab)
    }

    @Test(arguments: ["/log", "/sessions/1/chat", "/projects/1", "/chatsx"])
    func otherPagesAreNoTabRoot(path: String) {
        #expect(tabs.root(of: path) == nil)
    }

    @Test(arguments: [("/", "/"), ("/projects/1/tasks/new", "/"), ("/popovers/popover_proposal_3", "/"),
                      ("/needs_you", "/needs_you"), ("/needs_you/popovers/popover_command_approval_request_7", "/needs_you"),
                      ("/sessions/abc/chat", "/chats"), ("/sessions/abc/screen", "/chats"),
                      ("/chats", "/chats"), ("/log?project=1", "/settings"), ("/map", "/settings")])
    func entryPointsOpenInTheirTab(path: String, tab: String) {
        #expect(tabs.home(for: path).path == tab)
    }

    @Test func aChangedListChangesWhatIsARootAndWhatSwitches() {
        let changed = [tabs[0], tabs[1], tabs[4], AppTab(path: "/log", title: "Log")]
        #expect(changed.root(of: "/log")?.path == "/log")
        #expect(changed.switchTarget(path: "/log", hasQuery: false, clearAll: false, from: "/settings", stackDepth: 1)?.path == "/log")
        #expect(changed.root(of: "/chats") == nil)
        #expect(changed.switchTarget(path: "/chats", hasQuery: false, clearAll: false, from: "/", stackDepth: 1) == nil)
    }

    @Test func aTabAddedByTheWebTakesItsOwnPage() {
        let more = tabs + [AppTab(path: "/log", title: "Log")]
        #expect(more.home(for: "/log").path == "/log")
    }

    @Test func aMissingTabFallsBackToTheDashboardThenTheFirst() {
        #expect([tabs[0], tabs[1]].home(for: "/sessions/1/chat").path == "/")
        #expect([tabs[0], tabs[4]].home(for: "/sessions/1/chat").path == "/needs_you")
    }

    @Test(arguments: [("/chats", false, false, "/", 1, String?.some("/chats")),
                      ("/", false, false, "/chats", 1, "/"),
                      ("/needs_you", false, false, "/needs_you", 2, "/needs_you"),
                      // `/`'s clear_all in its own tab already resets it.
                      ("/", false, true, "/", 2, nil),
                      ("/", false, true, "/settings", 1, "/"),
                      // a tab's own start
                      ("/chats", false, false, "/chats", 0, nil),
                      ("/sessions/1/chat", false, false, "/", 1, nil),
                      // a query link: in its own tab at its root it is a visit (also `/`, whose clear_all rule doesn't match
                      // `/?x`), from a pushed page or another tab it switches, bare it always does
                      ("/consumption", true, false, "/consumption", 1, nil),
                      ("/", true, false, "/", 1, nil),
                      ("/consumption", true, false, "/consumption", 2, "/consumption"),
                      ("/", true, false, "/", 3, "/"),
                      ("/consumption", true, false, "/chats", 1, "/consumption"),
                      ("/consumption", false, false, "/consumption", 1, "/consumption")])
    func rootLinksSwitchTabs(path: String, hasQuery: Bool, clearAll: Bool, from: String, depth: Int, target: String?) {
        #expect(tabs.switchTarget(path: path, hasQuery: hasQuery, clearAll: clearAll, from: from, stackDepth: depth)?.path == target)
    }

    @Test(arguments: [("/consumption?range=30d&by=model", "/consumption?range=30d&by=model"),
                      ("/consumption", "/consumption"), ("/consumption/", "/consumption"), ("/", "https://cc.test"),
                      ("/?x=1", "/?x=1")])
    func aRootLinkShowsWhatItNames(link: String, shown: String) {
        let base = URL(string: "https://cc.test")!
        let tab = tabs.root(of: link)!
        #expect(tab.rootURL(for: URL(string: link, relativeTo: base)!.absoluteURL, base: base).absoluteString
                == URL(string: shown, relativeTo: base)!.absoluteURL.absoluteString)
    }
}

struct TabPreloaderTests {
    /// Before any signed-in page has rendered, nothing preloads (the first one may be the Access login).
    @Test func waitsUntilASignedInPageHasRendered() {
        var preloader = TabPreloader()
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == nil)
        preloader.visitFailed(in: "/needs_you")
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == nil)
    }

    @Test func preloadsTheOtherTabsOneAtATimeAndOnlyOnce() {
        var preloader = TabPreloader()
        var loaded: Set<String> = ["/needs_you"]
        preloader.pageRendered(in: "/needs_you")
        for path in ["/", "/chats", "/consumption", "/settings"] {
            #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: loaded) == path)
            loaded.insert(path)
            #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: loaded) == nil)
            preloader.pageRendered(in: "/needs_you")  // another tab's refresh doesn't end the one in flight
            preloader.pageRendered(in: nil)  // nor does a sheet
            #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: loaded) == nil)
            preloader.pageRendered(in: path)
        }
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == nil)
    }

    @Test func waitsForTheSelectedTab() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/needs_you")
        #expect(preloader.next(tabs: tabs, selected: "/chats", loaded: ["/needs_you", "/chats"]) == nil)
        preloader.pageRendered(in: "/chats")
        #expect(preloader.next(tabs: tabs, selected: "/chats", loaded: ["/needs_you", "/chats"]) == "/")
    }

    @Test func aFailedPreloadMovesOn() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/needs_you")
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == "/")
        preloader.visitFailed(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == "/chats")
    }

    @Test func aDroppedTabInFlightUnblocksTheRestAndANewOnePreloads() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/needs_you")
        #expect(preloader.next(tabs: tabs, selected: "/needs_you", loaded: ["/needs_you"]) == "/")
        let changed = [tabs[0], tabs[2], AppTab(path: "/log", title: "Log")]
        #expect(preloader.next(tabs: changed, selected: "/needs_you", loaded: ["/needs_you"]) == "/chats")
        preloader.pageRendered(in: "/chats")
        #expect(preloader.next(tabs: changed, selected: "/needs_you", loaded: ["/needs_you", "/chats"]) == "/log")
    }
}
