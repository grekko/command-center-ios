import CompanionKit
import Foundation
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

@Suite("The Access session's end, read from its JWT (SB-6)")
struct JWTExpiryTests {
    /// Like `bin/stub-server`'s `jwt()`: base64url without `=` padding.
    func part(_ json: String) -> String {
        Data(json.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func token(_ payload: String) -> String { "\(part(#"{"alg":"none"}"#)).\(part(payload)).sig" }

    static let paddings = [#"{"exp":1}"#, #"{"exp":12}"#, #"{"exp":123}"#]

    @Test(arguments: paddings)
    func everyPadding(payload: String) throws {
        let exp = try #require(Double(payload.filter(\.isNumber)))
        #expect(jwtExpiry(token(payload)) == Date(timeIntervalSince1970: exp))
    }

    @Test func paddingsCovered() {
        #expect(Set(Self.paddings.map { Data($0.utf8).base64EncodedString().count { $0 == "=" } }) == [0, 1, 2])
    }

    @Test func urlSafeAlphabet() {
        // "??" and "~~" put "/" and "+" into base64, "_" and "-" into base64url.
        let payload = #"{"n":"??~~??~~","exp":1700000000}"#
        #expect(part(payload).contains("_") && part(payload).contains("-"))
        #expect(jwtExpiry(token(payload)) == Date(timeIntervalSince1970: 1_700_000_000))
    }

    @Test func fractionalExp() {
        #expect(jwtExpiry(token(#"{"exp":1700000000.5}"#)) == Date(timeIntervalSince1970: 1_700_000_000.5))
    }

    @Test(arguments: [
        "\(String(repeating: "a", count: 4)).\(Data(#"{"iat":1}"#.utf8).base64EncodedString()).sig",
        "a.not json.sig",
        "a.\(Data("not json".utf8).base64EncodedString()).sig",
        "a.\(Data(#"{"exp":1}"#.utf8).base64EncodedString())",
        "a.\(Data(#"{"exp":1}"#.utf8).base64EncodedString()).sig.extra",
        "",
        "a.\(Data(#"{"exp":"soon"}"#.utf8).base64EncodedString()).sig",
    ])
    func noExpiry(token: String) {
        #expect(jwtExpiry(token) == nil)
    }
}

@Suite("The Card Device cookie (NC-22)")
struct DeviceCookieTests {
    @Test func cookie() throws {
        let cookie = try #require(deviceCookie(apnsToken: Data([0x0a, 0xff]), base: base, now: Date(timeIntervalSince1970: 0)))
        #expect(cookie.name == "cc_device")
        #expect(cookie.value == "0aff")
        #expect(cookie.domain == "cc.grekko.de")
        #expect(cookie.path == "/")
        #expect(cookie.isSecure)
        #expect(cookie.expiresDate == Date(timeIntervalSince1970: 400 * 86_400))
    }

    @Test func localStubIsNotSecure() throws {
        let cookie = try #require(deviceCookie(apnsToken: Data([1]), base: URL(string: "http://localhost:3999")!))
        #expect(cookie.domain == "localhost")
        #expect(!cookie.isSecure)
    }

    @Test func onlyScopedUnexpiredIdentity() throws {
        let current = Date(timeIntervalSince1970: 1_000)
        let url = URL(string: "https://cc.grekko.de/native/live_activities")!
        let good = try #require(deviceCookie(apnsToken: Data([0xa1]), base: base, now: current))
        #expect(deviceCookieValue(in: [good], for: url, now: current) == "a1")
        let wrongHost = try #require(deviceCookie(apnsToken: Data([1]), base: URL(string: "https://other.grekko.de")!, now: current))
        #expect(deviceCookieValue(in: [wrongHost], for: url, now: current) == nil)
        #expect(deviceCookieValue(in: [good], for: url, now: current.addingTimeInterval(401 * 86_400)) == nil)
        #expect(deviceCookieValue(in: [good], for: URL(string: "http://cc.grekko.de/native/live_activities")!, now: current) == nil)
    }
}
