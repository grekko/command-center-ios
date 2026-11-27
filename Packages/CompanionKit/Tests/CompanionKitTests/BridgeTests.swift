import CompanionKit
import Foundation
import Testing

private func decode<T: Decodable>(_ json: String) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))  // Hotwire.config.jsonDecoder: a plain JSONDecoder
}

@Suite("form bridge component (NV-1…3)")
struct FormBridgeTests {
    @Test func connectCarriesTheSubmitTitle() throws {
        let data: FormConnect = try decode(#"{"submitTitle":"Start","metadata":{"url":"https://cc.grekko.de/projects/1/tasks/new"}}"#)
        #expect(data.submitTitle == "Start")
    }

    @Test func answeredSubmitThenCloseIsASuccess() {
        var form = FormSubmission()
        form.receive("connect")
        form.receive("submitDisabled")
        #expect(form.isSending)
        #expect(!form.isAnswered)
        form.receive("submitEnabled")
        #expect(!form.isSending)
        #expect(form.isAnswered)
    }

    @Test func closingWithoutSubmitIsNoSuccess() {
        var form = FormSubmission()
        form.receive("connect")
        #expect(!form.isAnswered)
        form.receive("submitEnabled")  // no submit started
        #expect(!form.isAnswered)
    }

    /// A 422 re-renders the form in the sheet: its controller connects again, and the sheet stays.
    @Test func reconnectAfterAnAnswerStartsOver() {
        var form = FormSubmission()
        form.receive("submitDisabled")
        form.receive("submitEnabled")
        form.receive("connect")
        #expect(!form.isAnswered)
        #expect(!form.isSending)
    }

    /// #491: a sheet form answers the app with a redirect to /refresh_historical_location, `?alert=1` when it failed.
    @Test func onlyAnAnswerWithoutAlertIsASuccess() {
        var form = FormSubmission()
        form.receive("submitDisabled")
        form.receive("submitEnabled")
        let ok = URL(string: "https://cc.grekko.de/refresh_historical_location")!
        #expect(form.succeeded(closedBy: ok))
        #expect(!form.succeeded(closedBy: URL(string: "https://cc.grekko.de/refresh_historical_location?alert=1")!))
        #expect(!FormSubmission().succeeded(closedBy: ok))
        #expect(!form.succeeded(closedBy: URL(string: "https://cc.grekko.de/")!))  // any other navigation, e.g. after a login
    }

    @Test func unknownEventsChangeNothing() {
        var form = FormSubmission()
        form.receive("submitDisabled")
        form.receive("somethingNew")
        #expect(form.isSending)
    }
}

@Suite("menu bridge component (NV-4…6)")
struct MenuBridgeTests {
    /// The shape Hotwire Native's demo sends: no `destructive`.
    @Test func decodesTheDemoShape() throws {
        let data: MenuDisplay = try decode("""
            {"title":"Select an option","items":[{"title":"Option One","index":0},{"title":"Option Two","index":1}],
             "source":{"x":16,"y":200.5,"width":120,"height":44},"metadata":{"url":"https://example.com"}}
            """)
        #expect(data.title == "Select an option")
        #expect(data.items == [.init(title: "Option One", index: 0), .init(title: "Option Two", index: 1)])
        #expect(data.source == .init(x: 16, y: 200.5, width: 120, height: 44))
    }

    /// The Command Center's Worker card: End and Stop destructive, no title target, perhaps no source.
    @Test func decodesTheCommandCenterShape() throws {
        let data: MenuDisplay = try decode("""
            {"items":[{"title":"Restart","index":0,"destructive":false},{"title":"Stop","index":1,"destructive":true},
             {"title":"End","index":2,"destructive":"true"}]}
            """)
        #expect(data.title == nil)
        #expect(data.source == nil)
        #expect(data.items.map(\.destructive) == [false, true, true])
    }

    /// Disabled items are left out by the web side, so an item's index is its place among the targets, not in the list.
    @Test func keepsTheWebIndexOfEachItem() throws {
        let data: MenuDisplay = try decode(#"{"items":[{"title":"End","index":2}]}"#)
        #expect(data.items.first?.index == 2)
    }

    @Test func selectionRepliesWithTheIndex() throws {
        let json = try JSONEncoder().encode(MenuSelection(selectedIndex: 2))
        #expect(String(decoding: json, as: UTF8.self) == #"{"selectedIndex":2}"#)
    }
}

@Suite("composer bridge component (NV-9…14)")
struct ComposerBridgeTests {
    /// `bridge--composer`'s connect (Command Center `composer_controller.js`), with the bridge's metadata.
    @Test func connectCarriesTheSessionAndPlaceholder() throws {
        let data: ComposerConnect = try decode(#"{"sessionId":"0c9a7e2d","placeholder":"Message","metadata":{"url":"https://cc.grekko.de/sessions/0c9a7e2d/chat"}}"#)
        #expect(data == ComposerConnect(sessionId: "0c9a7e2d", placeholder: "Message"))
        #expect(try (decode(#"{"ok":false}"#) as ComposerSent).ok == false)
    }

    /// The reply to connect always carries `images`, empty until photos (stage 3).
    @Test func sendRepliesWithTextAndNoImages() throws {
        let json = try JSONEncoder().encode(ComposerSend(text: "Hi \"you\""))
        let object = try JSONSerialization.jsonObject(with: json) as! [String: Any]
        #expect(object["text"] as? String == #"Hi "you""#)
        #expect((object["images"] as? [Any])?.isEmpty == true)
    }

    @Test func okClearsOnlyTheTextThatWasSent() {
        var sending = ComposerSending()
        sending.send("hello")
        #expect(sending.isSending)
        let cleared = sending.sent(ok: true, current: "hello")
        #expect(cleared)
        #expect(!sending.isSending)

        sending.send("hello")
        let clearedLonger = sending.sent(ok: true, current: "hello, and more")
        #expect(!clearedLonger)  // typed between the tap and `sent`: it stays
        #expect(!sending.isSending)
    }

    @Test func refusalKeepsTheText() {
        var sending = ComposerSending()
        sending.send("!status")
        let cleared = sending.sent(ok: false, current: "!status")
        #expect(!cleared)
        #expect(!sending.isSending)
    }

    /// A `sent` with no send of this page's (a stale one) clears nothing; a new connect (a reload between the tap
    /// and `sent`) frees Send again.
    @Test func staleSentAndReconnect() {
        var sending = ComposerSending()
        let cleared = sending.sent(ok: true, current: "")
        #expect(!cleared)
        sending.send("hello")
        sending = ComposerSending()
        #expect(!sending.isSending)
    }

    @Test func draftsArePerSessionAndAnEmptyOneIsGone() throws {
        let defaults = try #require(UserDefaults(suiteName: "ComposerDraftsTests"))
        defaults.removePersistentDomain(forName: "ComposerDraftsTests")
        let drafts = ComposerDrafts(defaults)
        #expect(drafts["a"] == "")
        drafts["a"] = "half a thought"
        drafts["b"] = "other"
        #expect(ComposerDrafts(defaults)["a"] == "half a thought")
        drafts["a"] = ""
        #expect(defaults.object(forKey: "composerDraft.a") == nil)
        #expect(drafts["b"] == "other")
    }

    /// connect: a new Session shows its draft, the same Session (a reload) keeps the box's text, and either frees Send.
    @Test func connectLoadsTheDraftOnlyForANewSession() throws {
        let defaults = try #require(UserDefaults(suiteName: "ComposerStateTests"))
        defaults.removePersistentDomain(forName: "ComposerStateTests")
        let drafts = ComposerDrafts(defaults)
        drafts["a"] = "draft a"
        var state = ComposerState()
        let first = state.connect(ComposerConnect(sessionId: "a", placeholder: ""), current: "", drafts: drafts)
        #expect(first == "draft a")
        #expect(state.sessionId == "a")

        state.sending.send("typed since")
        let reload = state.connect(ComposerConnect(sessionId: "a", placeholder: ""), current: "typed since", drafts: drafts)
        #expect(reload == "typed since")
        #expect(!state.sending.isSending)

        let other = state.connect(ComposerConnect(sessionId: "b", placeholder: ""), current: "typed since", drafts: drafts)
        #expect(other == "")
        #expect(state.sessionId == "b")
    }

    /// edit (the Send Queue's Edit, send_queue_controller.js): the send's text goes after the box's, a new line between.
    @Test func editAppendsAfterTheText() throws {
        let edit: ComposerEdit = try decode(#"{"text":"queued one","metadata":{"url":"https://cc.grekko.de/sessions/a/chat"}}"#)
        #expect(edit.appended(to: "") == "queued one")
        #expect(edit.appended(to: "mine") == "mine\nqueued one")
        #expect(ComposerEdit(text: "").appended(to: "mine") == "mine")
    }
}
