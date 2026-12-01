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

/// The `cc_device` cookie (NC-22): this device's APNs token, so Dashboard Settings knows which registered device views it
/// and offers "Needs-you Card on this device". 400 days, the longest a browser keeps a cookie; set again at every launch.
public func deviceCookie(apnsToken: Data, base: URL, now: Date = .now) -> HTTPCookie? {
    guard let host = base.host() else { return nil }
    var properties: [HTTPCookiePropertyKey: Any] = [.name: "cc_device", .value: apnsToken.hex, .domain: host, .path: "/",
                                                    .expires: now.addingTimeInterval(400 * 86_400)]
    if base.scheme == "https" { properties[.secure] = "TRUE" }
    return HTTPCookie(properties: properties)
}

/// The device identity in the cookie snapshot for a native request.
public func deviceCookieValue(in cookies: [HTTPCookie], for url: URL, now: Date = .now) -> String? {
    guard let host = url.host() else { return nil }
    return cookies.first {
        $0.name == "cc_device" && $0.domain.trimmingPrefix(".") == host &&
        $0.path == "/" && (!$0.isSecure || url.scheme == "https") &&
        ($0.expiresDate == nil || $0.expiresDate! > now)
    }?.value
}
