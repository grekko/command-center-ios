/// Whether a web view cookie of `domain` goes with a request to `host`: the cookie's own host or a parent domain
/// (a leading dot ignored), never a lookalike that only ends in the same letters.
public func cookieMatches(domain: String, host: String) -> Bool {
    let domain = String(domain.trimmingPrefix("."))
    return host == domain || host.hasSuffix("." + domain)
}
