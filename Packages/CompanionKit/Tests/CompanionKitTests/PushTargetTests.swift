import CompanionKit
import Foundation
import Testing

@Suite("App Push target (AP-1…4, NC-6)")
struct PushTargetTests {
    @Test func pathOpensThePage() throws {
        #expect(PushTarget(userInfo: try payload("low-disk")) == .page("/needs_you"))
        #expect(PushTarget(userInfo: try payload("low-disk-satellite")) == .page("/needs_you"))
        #expect(PushTarget(userInfo: ["path": "/projects/1"]) == .page("/projects/1"))
        #expect(PushTarget(userInfo: try payload("api-error")) == .page("/sessions/1/chat"))
    }

    @Test(arguments: ["blocker", "blocker-still", "blocker-cleared"])
    func blockerPushesOpenTheNeedsYouPage(name: String) throws {
        #expect(PushTarget(userInfo: try payload(name)) == .page("/needs_you"))
    }

    @Test func urlOpensOutside() throws {
        #expect(PushTarget(userInfo: try payload("api-error-stray"))
            == .external(URL(string: "https://claude.ai/code/session_01ExampleStraySession0000")!))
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

    @Test func cardTapOpensTheNeedsYouTabWhateverTheTopPath() {
        #expect(PushTarget.cardTap == .page("/needs_you"))
        #expect(PushTarget(deepLink: PushTarget.cardTap.deepLink) == .page("/needs_you"))
        #expect(AppTab.initial.home(for: "/needs_you").path == "/needs_you")
        // a waiting card tap (cold start, behind the Access login) routes nothing extra: it is the first tab's root
        let base = URL(string: "https://cc.grekko.de/")!
        #expect(PushTarget.routeAfterStart(pending: PushTarget.cardTap, landed: nil, base: base, tabs: AppTab.initial) == nil)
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

@Suite("A push tapped before the Navigator is ready (AP-8)")
struct WaitingPushTargetTests {
    let project = URL(string: "https://cc.grekko.de/projects/1")!
    let other = URL(string: "https://cc.grekko.de/projects/2")!

    @Test func pendingWinsOverLanded() {
        #expect(PushTarget.routeAfterStart(pending: .page("/projects/1"), landed: other, base: base, tabs: AppTab.initial) == project)
        #expect(PushTarget.routeAfterStart(pending: nil, landed: other, base: base, tabs: AppTab.initial) == other)
    }

    @Test func theFirstTabsRootRoutesNothing() {
        let needsYou = URL(string: "https://cc.grekko.de/needs_you")!
        #expect(PushTarget.routeAfterStart(pending: nil, landed: needsYou, base: base, tabs: AppTab.initial) == nil)
        #expect(PushTarget.routeAfterStart(pending: .page("/needs_you?x=1"), landed: other, base: base, tabs: AppTab.initial) == nil)
        #expect(PushTarget.routeAfterStart(pending: nil, landed: nil, base: base, tabs: AppTab.initial) == nil)
    }

    @Test func theDashboardIsRoutedSinceProjectsIsNotFirst() {
        let dashboard = URL(string: "https://cc.grekko.de/")!
        #expect(PushTarget.routeAfterStart(pending: nil, landed: dashboard, base: base, tabs: AppTab.initial) == dashboard)
        #expect(PushTarget.routeAfterStart(pending: .dashboard, landed: URL(string: "https://cc.grekko.de/needs_you")!, base: base, tabs: AppTab.initial) == dashboard)
    }

    @Test func theStartTabIsNeedsYouWhereverTheWebListsIt() {
        let projectsFirst = [AppTab.initial[2], AppTab.initial[1]]
        let dashboard = URL(string: "https://cc.grekko.de/")!
        let needsYou = URL(string: "https://cc.grekko.de/needs_you")!
        #expect(PushTarget.routeAfterStart(pending: nil, landed: dashboard, base: dashboard, tabs: projectsFirst) == dashboard)
        #expect(PushTarget.routeAfterStart(pending: nil, landed: needsYou, base: dashboard, tabs: projectsFirst) == nil)
    }
}
