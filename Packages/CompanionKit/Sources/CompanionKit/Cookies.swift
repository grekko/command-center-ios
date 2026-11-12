import Foundation

/// Whether a web view cookie of `domain` goes with a request to `host`: the cookie's own host or a parent domain
/// (a leading dot ignored), never a lookalike that only ends in the same letters.
public func cookieMatches(domain: String, host: String) -> Bool {
    let domain = String(domain.trimmingPrefix("."))
    return host == domain || host.hasSuffix("." + domain)
}

/// The `exp` of a JWT such as the `CF_Authorization` cookie's value: the Access session's end (SB-6).
/// Nil for anything but three dot-separated parts whose middle one is base64url JSON with a numeric `exp`.
public func jwtExpiry(_ token: String) -> Date? {
    let parts = token.split(separator: ".")
    guard parts.count == 3 else { return nil }
    var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    guard let data = Data(base64Encoded: payload),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let exp = json["exp"] as? TimeInterval else { return nil }
    return Date(timeIntervalSince1970: exp)
}
