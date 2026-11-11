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

    @Test func unchangedWithItsIconDoesNothing() {
        #expect(Theme.linear.follow(current: .linear, actualIcon: "AppIcon-Linear") == .init(restyle: false, setIcon: false))
        #expect(Theme.default.follow(current: .default, actualIcon: nil) == .init(restyle: false, setIcon: false))
    }

    @Test func unchangedWithAnIconOwedSetsOnlyTheIcon() {
        #expect(Theme.linear.follow(current: .linear, actualIcon: nil) == .init(restyle: false, setIcon: true))
    }

    @Test func changedDoesBoth() {
        #expect(Theme.paper.follow(current: .linear, actualIcon: "AppIcon-Linear") == .init(restyle: true, setIcon: true))
    }

    @Test func firstReadDoesBoth() {
        #expect(Theme.glass.follow(current: nil, actualIcon: nil) == .init(restyle: true, setIcon: true))
    }

    @Test func firstReadWithItsIconOnlyRestyles() {
        #expect(Theme.glass.follow(current: nil, actualIcon: "AppIcon-Glass") == .init(restyle: true, setIcon: false))
    }
}

