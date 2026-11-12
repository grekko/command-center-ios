import CompanionKit
import Foundation
import Testing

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

@Suite("Which external links the app hands on (SB-5)")
struct OpensOutsideTests {
    @Test(arguments: ["https://claude.ai/x", "http://example.com/", "mailto:a@b.de", "tel:+49301234", "HTTPS://claude.ai/x"])
    func handedOn(link: String) {
        #expect(LinkPolicy.opensOutside(URL(string: link)!))
    }

    @Test(arguments: ["javascript:alert(1)", "file:///etc/passwd", "data:text/html,x", "cc-ios://open?path=/", "shortcuts://run", "/projects/1"])
    func kept(link: String) {
        #expect(!LinkPolicy.opensOutside(URL(string: link)!))
    }
}
