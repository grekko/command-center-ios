import Foundation
import Testing
@testable import CompanionKit

struct LoadedPageTests {
    private let base = "https://cc.grekko.de"

    @Test func onlyAVisitAnsweredByTheServerNamesItsPage() {
        #expect(LoadedPage.url(message: ["loaded": "https://cc.grekko.de/chats"]) == URL(string: "https://cc.grekko.de/chats"))
        #expect(LoadedPage.url(message: ["loaded": NSNull()]) == nil)  // Back from Turbo's cache, a morph
        #expect(LoadedPage.url(message: ["tabs": []]) == nil)
        #expect(LoadedPage.url(message: "loaded") == nil)
    }

    @Test func comparesPathAndQuery() {
        func same(_ a: String, _ b: String) -> Bool { LoadedPage.isSame(URL(string: base + a)!, URL(string: base + b)!) }
        #expect(same("", "/"))  // the Projects tab starts at the bare base URL, the page calls itself "/"
        #expect(same("/chats", "/chats#message_3"))
        #expect(same("/consumption?range=7", "/consumption?range=7"))
        #expect(!same("/consumption?range=7", "/consumption?range=30"))
        #expect(!same("/consumption", "/consumption?range=7"))
        #expect(!same("/", "/sessions/1/chat"))
    }
}
