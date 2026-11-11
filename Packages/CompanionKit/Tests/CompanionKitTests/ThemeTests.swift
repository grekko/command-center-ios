import CompanionKit
import Testing

@Suite("Theme: icon and light or dark follow the Command Center's Theme (SB-27)")
struct ThemeTests {
    @Test(arguments: [("default", Theme.default), ("glass", .glass), ("linear", .linear), ("paper", .paper)])
    func readsTheCookie(value: String, theme: Theme) {
        #expect(Theme(cookie: value) == theme)
    }

    @Test(arguments: [nil, "", "Linear", "solarized"] as [String?])
    func missingOrUnknownIsDefault(value: String?) {
        #expect(Theme(cookie: value) == .default)
    }

    @Test func defaultKeepsThePrimaryIcon() {
        #expect(Theme.default.iconName == nil)
    }

    @Test func othersHaveTheirOwnIcon() {
        #expect(Theme.glass.iconName == "AppIcon-Glass")
        #expect(Theme.linear.iconName == "AppIcon-Linear")
        #expect(Theme.paper.iconName == "AppIcon-Paper")
    }

    @Test func linearIsAlwaysDarkPaperAlwaysLight() {
        #expect(Theme.default.appearance == .system)
        #expect(Theme.glass.appearance == .system)
        #expect(Theme.linear.appearance == .dark)
        #expect(Theme.paper.appearance == .light)
    }
}

@Suite("Which web view cookies go with a request (SB-6, SB-27)")
struct CookieMatchTests {
    @Test(arguments: [".grekko.de", "grekko.de", "cc.grekko.de", ".cc.grekko.de"])
    func ownAndParentDomainsMatch(domain: String) {
        #expect(cookieMatches(domain: domain, host: "cc.grekko.de"))
    }

    @Test func anotherHostDoesNot() {
        #expect(!cookieMatches(domain: "127.0.0.1", host: "localhost"))
    }

    @Test func aLookalikeDoesNot() {
        #expect(!cookieMatches(domain: "cc.grekko.de", host: "evilcc.grekko.de"))
        #expect(!cookieMatches(domain: "evilcc.grekko.de", host: "cc.grekko.de"))
    }
}
