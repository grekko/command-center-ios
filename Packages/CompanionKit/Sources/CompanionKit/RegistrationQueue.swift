import Foundation

/// `UNAuthorizationStatus` without UserNotifications: everything but undecided and allowed is "other" (denied, and the
/// provisional and ephemeral statuses, which this app never requests).
public enum NotificationPermission: Sendable { case notDetermined, authorized, other }

/// What to do about push right now (SB-7).
public enum PushStep: Equatable, Sendable { case none, register, ask }

/// The latest registration inputs and the one report currently being sent. A completion only
/// settles the exact revision it sent; a later token or Card change remains pending.
public struct RegistrationQueue {
    public struct Device: Equatable, Sendable {
        public let apnsToken: Data
        public let pushToStartToken: Data?
        public let liveActivityIDs: [String]
    }

    public struct Card: Equatable, Sendable {
        public let id: String
        public let token: Data
    }

    public struct Report: Equatable, Sendable {
        public let device: Device?
        public let card: Card?
        fileprivate let revision: Int
    }

    private struct Pending<Value: Equatable> {
        var value: Value
        var revision: Int
        var delivered: Int?
        var failed: (revision: Int, pageLoad: Int)?
        /// The `cc_device` a Card report was last sent under.
        var sentUnder: String?
    }

    private var device: Pending<Device>?
    private var pushToStartToken: Data?
    private var cards: [String: Pending<Data>] = [:]
    private var runningCardIDs: Set<String> = []
    private var nextRevision = 0
    private var pageLoad = 0
    private var inFlight: Report?

    public init() {}

    public mutating func setAPNsToken(_ token: Data) {
        guard device?.value.apnsToken != token else { return }
        updateDevice(apnsToken: token, pushToStartToken: pushToStartToken)
        // A Card sent under another device identity must be sent again under this one.
        for (id, card) in cards where card.sentUnder.map({ $0 != token.hex }) ?? false { reviseCard(id) }
    }

    public mutating func setPushToStartToken(_ token: Data) {
        guard pushToStartToken != token else { return }
        pushToStartToken = token
        if let device { updateDevice(apnsToken: device.value.apnsToken, pushToStartToken: token) }
    }

    public mutating func setRunningCardIDs(_ ids: Set<String>) {
        guard ids != runningCardIDs else { return }
        runningCardIDs = ids
        if let device { updateDevice(apnsToken: device.value.apnsToken, pushToStartToken: device.value.pushToStartToken) }
    }

    public mutating func setCardToken(_ token: Data, for id: String) {
        guard cards[id]?.value != token else { return }
        nextRevision += 1
        cards[id] = Pending(value: token, revision: nextRevision)
    }

    /// Allowed and no APNs token yet in this launch: register, at launch, when the app becomes active (the permission
    /// alert closing) and on each signed-in page, which also retries a registration iOS never answered. Undecided and
    /// not yet asking: ask. `device` exists only once `setAPNsToken` ran.
    public func pushStep(permission: NotificationPermission, asking: Bool) -> PushStep {
        switch permission {
        case .authorized: device == nil ? .register : .none
        case .notDetermined: asking ? .none : .ask
        case .other: .none
        }
    }

    /// A failed revision gets one more chance on the next signed-in page load.
    public mutating func signedInPageLoaded() { pageLoad += 1 }

    /// `deviceCookie` comes from the same cookie snapshot that the HTTP request will send.
    /// Before APNs calls back, a saved cookie is sufficient for a background Card report.
    public mutating func next(deviceCookie: String?) -> Report? {
        guard inFlight == nil, let deviceCookie,
              device?.value.apnsToken.hex == deviceCookie || device == nil else { return nil }
        // Cards first: a cold background wakeup may not last through a slow device POST.
        for id in cards.keys.sorted() {
            guard runningCardIDs.contains(id), let card = cards[id], eligible(card) else { continue }
            let report = Report(device: nil, card: Card(id: id, token: card.value), revision: card.revision)
            cards[id]?.sentUnder = deviceCookie
            inFlight = report
            return report
        }
        if let device, eligible(device) {
            let report = Report(device: device.value, card: nil, revision: device.revision)
            inFlight = report
            return report
        }
        return nil
    }

    public mutating func complete(_ report: Report, result: NativeAPI.Result) {
        guard inFlight == report else { return }
        inFlight = nil
        if report.device != nil, var pending = device {
            settle(&pending, revision: report.revision, result: result)
            device = pending
        } else if let id = report.card?.id, var pending = cards[id] {
            settle(&pending, revision: report.revision, result: result)
            cards[id] = pending
        }
    }

    private func eligible<Value>(_ pending: Pending<Value>) -> Bool {
        pending.delivered != pending.revision &&
            !(pending.failed?.revision == pending.revision && pending.failed?.pageLoad == pageLoad)
    }

    private mutating func settle<Value>(_ pending: inout Pending<Value>, revision: Int, result: NativeAPI.Result) {
        if result == .ok { pending.delivered = revision }
        else { pending.failed = (revision, pageLoad) }
    }

    private mutating func updateDevice(apnsToken: Data, pushToStartToken: Data?) {
        nextRevision += 1
        device = Pending(value: Device(apnsToken: apnsToken, pushToStartToken: pushToStartToken,
                                       liveActivityIDs: runningCardIDs.sorted()), revision: nextRevision)
    }

    private mutating func reviseCard(_ id: String) {
        guard var card = cards[id] else { return }
        nextRevision += 1
        card.revision = nextRevision
        cards[id] = card
    }
}
