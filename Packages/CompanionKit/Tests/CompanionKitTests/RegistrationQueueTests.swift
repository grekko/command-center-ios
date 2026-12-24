import Foundation
import Testing
@testable import CompanionKit

@Suite("Registration ordering")
struct RegistrationQueueTests {
    let cookie = "a1"

    @Test func deviceChangeDuringPost() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        let first = queue.next(deviceCookie: cookie)!
        queue.setPushToStartToken(Data([1]))
        queue.complete(first, result: .ok)
        let second = queue.next(deviceCookie: cookie)!
        #expect(second != first)
        #expect(second.device?.pushToStartToken == Data([1]))
    }

    @Test func rotatedCardDuringRetry() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let first = queue.next(deviceCookie: cookie)!
        queue.complete(first, result: .failed(500))
        #expect(queue.next(deviceCookie: cookie) == nil)
        queue.signedInPageLoaded()
        let retry = queue.next(deviceCookie: cookie)!
        queue.setCardToken(Data([2]), for: "card")
        queue.complete(retry, result: .ok)
        #expect(queue.next(deviceCookie: cookie)?.card?.token == Data([2]))
    }

    @Test func failedOldDeviceAllowsNewValue() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        let first = queue.next(deviceCookie: cookie)!
        queue.setPushToStartToken(Data([2]))
        queue.complete(first, result: .failed(nil))
        #expect(queue.next(deviceCookie: cookie)?.device?.pushToStartToken == Data([2]))
    }

    @Test func pageLoadsRetryOnlyOnce() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        let first = queue.next(deviceCookie: cookie)!
        queue.signedInPageLoaded()
        queue.signedInPageLoaded()
        #expect(queue.next(deviceCookie: cookie) == nil)
        queue.complete(first, result: .failed(500))
        #expect(queue.next(deviceCookie: cookie) == nil)
        queue.signedInPageLoaded()
        let retry = queue.next(deviceCookie: cookie)!
        queue.complete(retry, result: .ok)
        #expect(queue.next(deviceCookie: cookie) == nil)
    }

    @Test func endedCardIsDropped() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        let device = queue.next(deviceCookie: cookie)!
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        queue.setRunningCardIDs([])
        queue.complete(device, result: .ok)
        let refreshedDevice = queue.next(deviceCookie: cookie)!
        queue.complete(refreshedDevice, result: .ok)
        #expect(queue.next(deviceCookie: cookie) == nil)
    }

    @Test func failedOldCardAllowsNewValue() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let old = queue.next(deviceCookie: cookie)!
        queue.setCardToken(Data([2]), for: "card")
        queue.complete(old, result: .failed(500))
        #expect(queue.next(deviceCookie: cookie)?.card?.token == Data([2]))
    }

    @Test func cardWaitsForCookie() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        #expect(queue.next(deviceCookie: nil) == nil)
        #expect(queue.next(deviceCookie: cookie)?.card?.id == "card")
    }

    @Test func tokenBeforeCardBecomesActive() {
        var queue = RegistrationQueue()
        queue.setCardToken(Data([1]), for: "card")
        #expect(queue.next(deviceCookie: cookie) == nil)
        queue.setRunningCardIDs(["card"])
        #expect(queue.next(deviceCookie: cookie)?.card?.token == Data([1]))
    }

    @Test func savedCookieWorksBeforeAPNsCallback() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        #expect(queue.next(deviceCookie: "saved")?.card?.id == "card")
    }

    @Test func apnsChangeWaitsForMatchingCookie() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        #expect(queue.next(deviceCookie: "old") == nil)
        let first = queue.next(deviceCookie: cookie)!
        queue.setAPNsToken(Data([0xb2]))
        queue.complete(first, result: .ok)
        #expect(queue.next(deviceCookie: cookie) == nil)
        #expect(queue.next(deviceCookie: "b2")?.device?.apnsToken == Data([0xb2]))
    }

    @Test func pushToStartBeforeAPNs() {
        var queue = RegistrationQueue()
        queue.setPushToStartToken(Data([1]))
        queue.setAPNsToken(Data([0xa1]))
        #expect(queue.next(deviceCookie: cookie)?.device?.pushToStartToken == Data([1]))
    }

    @Test func cardResentAfterAPNsChange() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        drain(&queue, cookie: cookie)
        queue.setAPNsToken(Data([0xb2]))
        #expect(queue.next(deviceCookie: "b2")?.card?.token == Data([1]))
    }

    @Test func inFlightCardUnderOldAPNsIsResent() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let card = queue.next(deviceCookie: cookie)!
        #expect(card.card != nil)
        queue.setAPNsToken(Data([0xb2]))
        queue.complete(card, result: .ok)
        #expect(queue.next(deviceCookie: "b2")?.card?.token == Data([1]))
    }

    @Test func unchangedValuesQueueNothing() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        queue.setPushToStartToken(Data([1]))
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([2]), for: "card")
        drain(&queue, cookie: cookie)
        queue.setAPNsToken(Data([0xa1]))
        queue.setPushToStartToken(Data([1]))
        queue.setCardToken(Data([2]), for: "card")
        #expect(queue.next(deviceCookie: cookie) == nil)
    }

    @Test func cardEndingInFlightIsNotRequeued() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let card = queue.next(deviceCookie: cookie)!
        queue.setRunningCardIDs([])
        queue.complete(card, result: .failed(500))
        queue.signedInPageLoaded()
        #expect(queue.next(deviceCookie: cookie) == nil)
    }

    @Test func firstAPNsCallbackMatchingSavedCookieKeepsCard() {
        var queue = RegistrationQueue()
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let card = queue.next(deviceCookie: cookie)!
        queue.setAPNsToken(Data([0xa1])) // the callback arrives while the Card report is in flight
        queue.complete(card, result: .ok)
        let rest = drain(&queue, cookie: cookie)
        #expect(rest.count == 1 && rest.first?.device != nil)
    }

    @Test func cardsBeforeDevice() {
        var queue = RegistrationQueue()
        queue.setAPNsToken(Data([0xa1]))
        queue.setRunningCardIDs(["card"])
        queue.setCardToken(Data([1]), for: "card")
        let first = queue.next(deviceCookie: cookie)!
        #expect(first.card?.id == "card")
        queue.complete(first, result: .ok)
        #expect(queue.next(deviceCookie: cookie)?.device != nil)
    }

    @discardableResult
    private func drain(_ queue: inout RegistrationQueue, cookie: String) -> [RegistrationQueue.Report] {
        var sent: [RegistrationQueue.Report] = []
        while let report = queue.next(deviceCookie: cookie) {
            sent.append(report)
            queue.complete(report, result: .ok)
        }
        return sent
    }

    /// What the Registrar does with the notification permission at launch, when the app becomes active and on each signed-in page (SB-7).
    @Test func pushStepByPermissionAndToken() {
        var queue = RegistrationQueue()
        #expect(queue.pushStep(permission: .authorized, asking: false) == .register)
        #expect(queue.pushStep(permission: .notDetermined, asking: false) == .ask)
        #expect(queue.pushStep(permission: .notDetermined, asking: true) == .none)
        #expect(queue.pushStep(permission: .other, asking: false) == .none)
        // `appBecameActive()`, `start()` and the call after the request pass `mayAsk: false`, which reads as asking.
        #expect(queue.pushStep(permission: .authorized, asking: true) == .register)
        queue.setAPNsToken(Data([0xa1]))
        #expect(queue.pushStep(permission: .authorized, asking: false) == .none)
    }
}
