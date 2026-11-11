import Foundation

let base = URL(string: "https://cc.grekko.de")!

/// A file of this repo, by its path from the repo's root.
func repoFile(_ relativePath: String) -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: relativePath)
}

/// The payload files in docs/spec/payloads, which also feed `xcrun simctl push`.
func payload(_ name: String) throws -> [AnyHashable: Any] {
    try JSONSerialization.jsonObject(with: Data(contentsOf: repoFile("docs/spec/payloads/\(name).apns"))) as! [AnyHashable: Any]
}
