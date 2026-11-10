import Foundation

/// The content state of the Needs-you Card, decoded by ActivityKit from the Command Center's
/// Live Activity pushes. The JSON keys are the contract's (`top_title`, …), not Swift's (spec NC-1).
public struct NeedsYouState: Codable, Hashable, Sendable {
    public var count: Int
    public var topTitle: String
    public var topBody: String
    public var topPath: String?
    /// Set only when the top entry is a waiting Session's permission prompt the Card may answer (spec NC-11).
    public var topApprove: Approval?

    /// What the Card's Approve sends: the Session, and the digest of the Pending Request it showed, so the
    /// Command Center answers only that prompt and only while it still waits (ADR 0006).
    public struct Approval: Codable, Hashable, Sendable {
        public var sessionID: String
        public var digest: String

        public init(sessionID: String, digest: String) {
            self.sessionID = sessionID
            self.digest = digest
        }

        enum CodingKeys: String, CodingKey {
            case sessionID = "session_id"
            case digest
        }
    }

    public init(count: Int, topTitle: String, topBody: String, topPath: String?, topApprove: Approval? = nil) {
        self.count = count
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
        case topApprove = "top_approve"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        count = try container.decode(Int.self, forKey: .count)
        topTitle = try container.decodeIfPresent(String.self, forKey: .topTitle) ?? ""
        topBody = try container.decodeIfPresent(String.self, forKey: .topBody) ?? ""
        topPath = try container.decodeIfPresent(String.self, forKey: .topPath)
        // A malformed approval hides the button; it never stops the Card from showing.
        topApprove = try? container.decodeIfPresent(Approval.self, forKey: .topApprove)
    }
}
