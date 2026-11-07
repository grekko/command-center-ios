import Foundation

/// Where a link opens (spec SB-5): the Command Center and its Cloudflare Access login inside the app,
/// every other site outside it, so claude.ai links reach the Claude app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable { case app, external }

    /// The Cloudflare Access team domain that serves the login of cc.grekko.de.
    public static let accessHost = "grekko.cloudflareaccess.com"

    public static func destination(of url: URL, base: URL) -> Destination {
        if url.scheme == base.scheme, url.host() == base.host(), url.port == base.port { return .app }
        if url.scheme == "https", url.host() == accessHost { return .app }
        return .external
    }
}
