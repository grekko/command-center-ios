import Foundation

/// The content state of the Needs-you Card, decoded by ActivityKit from the Command Center's
/// Live Activity pushes. The JSON keys are the contract's (`top_title`, …), not Swift's (spec NC-1).
public struct NeedsYouState: Codable, Hashable, Sendable {
    public var count: Int
    public var topTitle: String
    public var topBody: String
    public var topPath: String?
    /// Why the top entry waits (spec NC-20): a Command Approval Request's why, or the waiting Session's title. Context only,
    /// never part of what Approve approves; nil when the Command Center sends none.
    public var topWhy: String?
    /// Set only when the Command Center marks the top entry as one the Card's Approve may answer (spec NC-11).
    public var topApprove: Approval?
    /// The Card's own feedback after an Approve tap (spec NC-19). Set only by the app's local update, never sent by
    /// the Command Center, so its next update clears it.
    public var approveStatus: ApproveStatus?

    public enum ApproveStatus: String, Codable, Hashable, Sendable {
        case approving, approved
        case alreadyDecided = "already_decided"
        case failed

        public init(after result: NativeAPI.Result) {
            self = switch result {
            case .ok: .approved
            case .alreadyDecided: .alreadyDecided
            case .needsLogin, .failed: .failed
            }
        }

        /// The timestamp of the app's local updates for a tap: before the tap's whole second. The Command Center stamps
        /// `aps.timestamp` in whole seconds when it pushes, after it took the Approve, so its update always outranks
        /// these: a mark that lands after it (a push the app's process hasn't seen yet) is dropped, never shown over it.
        public static func timestamp(tappedAt: Date) -> Date {
            Date(timeIntervalSince1970: tappedAt.timeIntervalSince1970.rounded(.down) - 1)
        }
    }

    /// What the Card's Approve sends (Command Center ADR 0020, amendment of 2026-11-10): which entry, and the digest of
    /// what the Card showed, so the Command Center acts only on that and only while it still waits (ADR 0006).
    /// The id goes into the endpoint's path, so it must fit its kind: else no Approval, and no button.
    public struct Approval: Codable, Hashable, Sendable {
        public enum Kind: String, Codable, Sendable {
            case commandRequest = "command_request"
            case permissionPrompt = "permission_prompt"
        }

        public let kind: Kind
        /// A Command Approval Request's id (a positive integer), or a waiting Session's id (a lowercase UUID).
        public let id: String
        public let digest: String

        public init?(kind: String, id: String, digest: String) {
            switch Kind(rawValue: kind) {
            case .commandRequest:
                guard let number = Int(id), number > 0 else { return nil }
                self.id = String(number)
            case .permissionPrompt:
                guard let uuid = UUID(uuidString: id) else { return nil }
                self.id = uuid.uuidString.lowercased()
            case nil: return nil
            }
            self.kind = Kind(rawValue: kind)!
            self.digest = digest
        }

        enum CodingKeys: String, CodingKey { case kind, id, digest }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            // A Command Approval Request's id comes as a JSON integer, a Session's as a string.
            let id = try (try? container.decode(Int.self, forKey: .id)).map(String.init) ?? container.decode(String.self, forKey: .id)
            guard let approval = Approval(kind: try container.decode(String.self, forKey: .kind), id: id,
                                          digest: try container.decode(String.self, forKey: .digest))
            else { throw DecodingError.dataCorruptedError(forKey: .id, in: container, debugDescription: "kind and id don't fit") }
            self = approval
        }
    }

    public init(count: Int, topTitle: String, topBody: String, topPath: String?, topWhy: String? = nil, topApprove: Approval? = nil) {
        self.count = count
        self.topWhy = topWhy
        self.topTitle = topTitle
        self.topBody = topBody
        self.topPath = topPath
        self.topApprove = topApprove
    }

    enum CodingKeys: String, CodingKey {
        case count
        case topTitle = "top_title"
        case topBody = "top_body"
        case topPath = "top_path"
        case topWhy = "top_why"
        case topApprove = "top_approve"
        case approveStatus = "approve_status"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        count = try container.decode(Int.self, forKey: .count)
        topTitle = try container.decodeIfPresent(String.self, forKey: .topTitle) ?? ""
        topBody = try container.decodeIfPresent(String.self, forKey: .topBody) ?? ""
        topPath = try container.decodeIfPresent(String.self, forKey: .topPath)
        // A missing, empty or malformed why is left out; it never stops the Card from showing.
        topWhy = (try? container.decode(String.self, forKey: .topWhy)).flatMap { $0.isEmpty ? nil : $0 }
        // A malformed approval hides the button; it never stops the Card from showing.
        topApprove = try? container.decodeIfPresent(Approval.self, forKey: .topApprove)
        approveStatus = try? container.decodeIfPresent(ApproveStatus.self, forKey: .approveStatus)
    }
}
