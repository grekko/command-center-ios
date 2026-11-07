import Foundation

/// The content state of the Needs-you Card, decoded by ActivityKit from the Command Center's
/// Live Activity pushes. The JSON keys are the contract's (`top_title`, …), not Swift's (spec NC-1).
public struct NeedsYouState: Codable, Hashable, Sendable {
    public var count: Int
    public var topTitle: String
    public var topBody: String
    public var topPath: String?

    public init(count: Int, topTitle: String, topBody: String, topPath: String?) {
        self.count = count
        self.topTitle = topTitle
        self.topBody = topBody
        self.topPath = topPath
    }

    enum CodingKeys: String, CodingKey {
        case count
        case topTitle = "top_title"
        case topBody = "top_body"
        case topPath = "top_path"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        count = try container.decode(Int.self, forKey: .count)
        topTitle = try container.decodeIfPresent(String.self, forKey: .topTitle) ?? ""
        topBody = try container.decodeIfPresent(String.self, forKey: .topBody) ?? ""
        topPath = try container.decodeIfPresent(String.self, forKey: .topPath)
    }
}
