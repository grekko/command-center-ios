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

@Suite("composer bridge component (NV-9…19)")
struct ComposerBridgeTests {
    /// `bridge--composer`'s connect (Command Center `composer_controller.js`), with the bridge's metadata.
    @Test func connectCarriesTheSessionAndPlaceholder() throws {
        let data: ComposerConnect = try decode(#"{"sessionId":"0c9a7e2d","placeholder":"Message","metadata":{"url":"https://cc.grekko.de/sessions/0c9a7e2d/chat"}}"#)
        #expect(data == ComposerConnect(sessionId: "0c9a7e2d", placeholder: "Message"))
        #expect(try (decode(#"{"ok":false}"#) as ComposerSent).ok == false)
    }

    /// The reply to connect always carries `images`, empty for a text alone.
    @Test func sendRepliesWithTextAndNoImages() throws {
        let json = try JSONEncoder().encode(ComposerSend(text: "Hi \"you\""))
        let object = try JSONSerialization.jsonObject(with: json) as! [String: Any]
        #expect(object["text"] as? String == #"Hi "you""#)
        #expect((object["images"] as? [Any])?.isEmpty == true)
    }

    /// Photos as `composer_controller.js#compose` reads them: `[{name, type, data}]`, `data` the JPEG in base64.
    @Test func sendCarriesPhotosAsBase64JPEGs() throws {
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0])
        let json = try JSONEncoder().encode(ComposerSend(text: "", images: [ComposerImage(jpeg: jpeg, number: 2)]))
        let object = try JSONSerialization.jsonObject(with: json) as! [String: Any]
        let images = try #require(object["images"] as? [[String: String]])
        #expect(images == [["name": "photo-2.jpg", "type": "image/jpeg", "data": jpeg.base64EncodedString()]])
    }

    /// NV-19: the long side at most 2048 px, the aspect kept, never scaled up.
    @Test func photosAreScaledDownNeverUp() {
        #expect(ComposerImage.scaledSize(width: 4032, height: 3024) == (2048, 1536))
        #expect(ComposerImage.scaledSize(width: 3024, height: 4032) == (1536, 2048))
        #expect(ComposerImage.scaledSize(width: 1170, height: 2532) == (946, 2048))
        #expect(ComposerImage.scaledSize(width: 800, height: 600) == (800, 600))
        #expect(ComposerImage.scaledSize(width: 2048, height: 10) == (2048, 10))
    }

    /// NV-19: Send with non-blank text or a photo, greyed out while a photo loads; at most 5 photos.
    @Test func photosAllowSendAndCountToFive() throws {
        var photos = ComposerPhotos()
        #expect(!photos.canSend(text: "  \n"))
        #expect(photos.canSend(text: "hi"))
        #expect(photos.remaining == 5)

        let added = photos.add()
        let first = try #require(added)
        #expect(photos.isLoading)
        #expect(!photos.canSend(text: "hi"))
        photos.loaded(first, jpeg: Data([1]))
        #expect(photos.canSend(text: ""))
        #expect(photos.remaining == 4)

        for _ in 0..<4 { _ = photos.add() }
        #expect(photos.remaining == 0)
        #expect(photos.add() == nil)
    }

    /// A photo that fails to load is dropped; one removed while loading stays gone; names follow the order.
    @Test func photosLoadRemoveAndNameInOrder() throws {
        var photos = ComposerPhotos()
        let a = photos.add()!, b = photos.add()!, c = photos.add()!
        photos.loaded(c, jpeg: Data([3]))
        photos.remove(b)
        photos.loaded(b, jpeg: Data([2]))
        photos.loaded(a, jpeg: nil)
        #expect(photos.ids == [c])
        #expect(!photos.isLoading)
        #expect(photos.images == [ComposerImage(jpeg: Data([3]), number: 1)])
    }

    /// NV-11 with photos: cleared only when neither the text nor the photos changed between the tap and `sent`.
    @Test func okClearsOnlyWhenTextAndPhotosAreUnchanged() {
        let a = UUID(), b = UUID()
        var sending = ComposerSending()
        sending.send("", photos: [a])
        let cleared = sending.sent(ok: true, current: "", photos: [a])
        #expect(cleared)

        sending.send("", photos: [a])
        let added = sending.sent(ok: true, current: "", photos: [a, b])
        #expect(!added)

        sending.send("look", photos: [a, b])
        let removed = sending.sent(ok: true, current: "look", photos: [b])
        #expect(!removed)

        sending.send("!status", photos: [a])
        let refused = sending.sent(ok: false, current: "!status", photos: [a])
        #expect(!refused)
    }

    @Test func okClearsOnlyTheTextThatWasSent() {
        var sending = ComposerSending()
        sending.send("hello", photos: [])
        #expect(sending.isSending)
        let cleared = sending.sent(ok: true, current: "hello", photos: [])
        #expect(cleared)
        #expect(!sending.isSending)

        sending.send("hello", photos: [])
        let clearedLonger = sending.sent(ok: true, current: "hello, and more", photos: [])
        #expect(!clearedLonger)  // typed between the tap and `sent`: it stays
        #expect(!sending.isSending)
    }

    @Test func refusalKeepsTheText() {
        var sending = ComposerSending()
        sending.send("!status", photos: [])
        let cleared = sending.sent(ok: false, current: "!status", photos: [])
        #expect(!cleared)
        #expect(!sending.isSending)
    }

    /// A `sent` with no send of this page's (a stale one) clears nothing; a new connect (a reload between the tap
    /// and `sent`) frees Send again.
    @Test func staleSentAndReconnect() {
        var sending = ComposerSending()
        let cleared = sending.sent(ok: true, current: "", photos: [])
        #expect(!cleared)
        sending.send("hello", photos: [])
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

        state.sending.send("typed since", photos: [])
        let reload = state.connect(ComposerConnect(sessionId: "a", placeholder: ""), current: "typed since", drafts: drafts)
        #expect(reload == "typed since")
        #expect(!state.sending.isSending)

        _ = state.photos.add()
        _ = state.connect(ComposerConnect(sessionId: "a", placeholder: ""), current: "typed since", drafts: drafts)
        #expect(!state.photos.isEmpty)  // a reload keeps the photos

        let other = state.connect(ComposerConnect(sessionId: "b", placeholder: ""), current: "typed since", drafts: drafts)
        #expect(other == "")
        #expect(state.photos.isEmpty)  // another Session drops them
        #expect(state.sessionId == "b")
    }

    /// edit (the Send Queue's Edit, send_queue_controller.js): the send's text goes after the box's, a new line between.
    @Test func editAppendsAfterTheText() throws {
        let edit: ComposerEdit = try decode(#"{"text":"queued one","metadata":{"url":"https://cc.grekko.de/sessions/a/chat"}}"#)
        #expect(edit.appended(to: "") == "queued one")
        #expect(edit.appended(to: "mine") == "mine\nqueued one")
        #expect(ComposerEdit(text: "").appended(to: "mine") == "mine")
    }

    // The slash command list (NV-21).

    @Test func connectCarriesTheCommandsAndMissingMeansNone() throws {
        let with: ComposerConnect = try decode(#"{"sessionId":"a","placeholder":"","commands":[{"name":"compact","hint":"[focus]","description":"Compact"},{"name":"clear","hint":null,"description":null},{"name":"bare"}]}"#)
        #expect(with.commands == [
            ComposerCommand(name: "compact", hint: "[focus]", description: "Compact"),
            ComposerCommand(name: "clear", hint: nil, description: nil),
            ComposerCommand(name: "bare", hint: nil, description: nil),
        ])
        let without: ComposerConnect = try decode(#"{"sessionId":"a","placeholder":""}"#)
        #expect(without.commands.isEmpty)
    }

    /// `project` (the Project's own skills): true marks them; missing or `null` reads as false.
    @Test func commandProjectReadsMissingAndNullAsFalse() throws {
        let data: ComposerConnect = try decode(#"{"sessionId":"a","placeholder":"","commands":[{"name":"a","project":true},{"name":"b","project":false},{"name":"c","project":null},{"name":"d"}]}"#)
        #expect(data.commands.map(\.project) == [true, false, false, false])
    }

    /// A malformed `commands` must not take the Composer down: connect still decodes, with no list.
    @Test func malformedCommandsDecodeAsNone() throws {
        for commands in [#"[{"name":"a","hint":5}]"#, #"[{"hint":"x"}]"#, #"{"name":"a"}"#, "null", #"[{"name":"a","project":"yes"}]"#] {
            let data: ComposerConnect = try decode(#"{"sessionId":"a","placeholder":"Message","commands":\#(commands)}"#)
            #expect(data == ComposerConnect(sessionId: "a", placeholder: "Message"))
        }
    }

    @Test func listMatchesInLowerCase() {
        #expect(ComposerCommand.matching("/rev", in: Self.commands("Review")).map(\.name) == ["Review"])
    }

    private static func commands(_ names: String...) -> [ComposerCommand] { names.map { ComposerCommand(name: $0) } }

    @Test func listShowsForASlashAndPartOfANameOnly() {
        let all = Self.commands("clear", "compact", "review")
        func names(_ text: String) -> [String] { ComposerCommand.matching(text, in: all).map(\.name) }
        #expect(names("/") == ["clear", "compact", "review"])
        #expect(names("/CO") == ["compact"])
        #expect(names("/zzz").isEmpty)  // no match
        #expect(names("/compact ").isEmpty)  // a space closes it
        #expect(names("/co\nx").isEmpty)  // a second line
        #expect(names("co").isEmpty)  // no leading slash
        #expect(names("").isEmpty)
        #expect(names("/a:b-c_1").isEmpty)  // allowed characters, no such name
    }

    @Test func namesStartingWithComeBeforeNamesContaining() {
        let all = Self.commands("recompact", "compact", "x-co", "co")
        #expect(ComposerCommand.matching("/co", in: all).map(\.name) == ["compact", "co", "recompact", "x-co"])
    }

    @Test func listHoldsAtMostEight() {
        let all = (1...12).map { ComposerCommand(name: "c\($0 < 10 ? "0" : "")\($0)") }
        #expect(ComposerCommand.matching("/", in: all).map(\.name) == (1...8).map { "c0\($0)" })
    }

    @Test func pickingFillsNameAndSpace() {
        #expect(ComposerCommand(name: "review").filled == "/review ")
        #expect(ComposerCommand.matching(ComposerCommand(name: "review").filled, in: Self.commands("review")).isEmpty)
    }

    @Test func connectKeepsTheCommandsOfTheCurrentSession() throws {
        let defaults = try #require(UserDefaults(suiteName: "ComposerCommandsTests"))
        defaults.removePersistentDomain(forName: "ComposerCommandsTests")
        let drafts = ComposerDrafts(defaults)
        var state = ComposerState()
        let a = Self.commands("one")
        _ = state.connect(ComposerConnect(sessionId: "a", placeholder: "", commands: a), current: "", drafts: drafts)
        #expect(state.commands == a)
        _ = state.connect(ComposerConnect(sessionId: "a", placeholder: "", commands: Self.commands("one", "two")), current: "", drafts: drafts)
        #expect(state.commands.count == 2)  // a reload refreshes them
        _ = state.connect(ComposerConnect(sessionId: "b", placeholder: ""), current: "", drafts: drafts)
        #expect(state.commands.isEmpty)  // another Session replaces them
    }
}

@Suite("jump-menu bridge component (NV-23…25)")
struct JumpMenuBridgeTests {
    @Test func connectKeepsTheItemsInTheOrderSent() throws {
        let data: JumpMenuConnect = try decode("""
            {"items":[{"title":"Command Center","id":"project_3"},{"title":"Sample App","id":"project_1"}],"metadata":{"url":"https://cc.grekko.de/"}}
            """)
        #expect(data.items == [.init(title: "Command Center", id: "project_3"), .init(title: "Sample App", id: "project_1")])
    }

    /// NV-25: an item missing `title` or `id` (or with an empty or non-string one) is left out, the rest keep their order.
    @Test func dropsIncompleteItems() throws {
        let data: JumpMenuConnect = try decode("""
            {"items":[{"title":"A"},{"id":"project_2"},{"title":"C","id":"project_3"},{"title":"","id":"project_4"},{"title":5,"id":"project_5"},"x",{"title":"F","id":"project_6"}]}
            """)
        #expect(data.items.map(\.id) == ["project_3", "project_6"])
    }

    @Test func aMissingOrMalformedListReadsAsNone() throws {
        for json in [#"{}"#, #"{"items":null}"#, #"{"items":{"title":"A","id":"a"}}"#, #"{"items":"A"}"#] {
            #expect((try decode(json) as JumpMenuConnect).items.isEmpty)
        }
    }

    /// NV-25: each `connect` replaces the list; one with no usable item removes the button.
    @Test func aSecondConnectReplacesAndAnEmptyOneRemoves() throws {
        var menu = JumpMenu()
        #expect(!menu.showsButton)
        menu.connect(try decode(#"{"items":[{"title":"A","id":"a"},{"title":"B","id":"b"}]}"#))
        #expect(menu.showsButton)
        menu.connect(try decode(#"{"items":[{"title":"C","id":"c"}]}"#))
        #expect(menu.items == [.init(title: "C", id: "c")])
        menu.connect(try decode(#"{"items":[{"title":"D"}]}"#))
        #expect(!menu.showsButton)
        menu.connect(try decode(#"{"items":[{"title":"E","id":"e"}]}"#))
        menu.connect(try decode(#"{"items":[]}"#))
        #expect(!menu.showsButton)
    }

    @Test func selectionRepliesWithTheId() throws {
        let json = try JSONEncoder().encode(JumpMenuSelection(id: "project_3"))
        #expect(String(decoding: json, as: UTF8.self) == #"{"id":"project_3"}"#)
    }
}
