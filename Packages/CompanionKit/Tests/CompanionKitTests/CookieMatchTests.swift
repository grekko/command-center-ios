import CompanionKit
import Testing

@Suite("Which web view cookies go with a request (SB-6, SB-27)")
struct CookieMatchTests {
    @Test(arguments: [
        (".grekko.de", "cc.grekko.de", true),
        ("grekko.de", "cc.grekko.de", true),
        ("cc.grekko.de", "cc.grekko.de", true),
        (".cc.grekko.de", "cc.grekko.de", true),
        ("127.0.0.1", "localhost", false),
        ("cc.grekko.de", "evilcc.grekko.de", false),
        ("evilcc.grekko.de", "cc.grekko.de", false),
    ])
    func matches(domain: String, host: String, expected: Bool) {
        #expect(cookieMatches(domain: domain, host: host) == expected)
    }
}
