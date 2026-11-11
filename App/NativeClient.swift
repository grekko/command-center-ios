import CompanionKit
import Foundation
import WebKit

/// Sends `/native/*` requests with the Access cookie of the web views (spec SB-6, SB-8).
enum NativeClient {
    /// Copies the web view's cookies for the Command Center into the request first: in a background
    /// launch (a Push Action from the Lock Screen) no page has loaded, so `HTTPCookieStorage` may be empty.
    /// Redirects are not followed, so an expired Access session shows as a redirect, not as Access's login page.
    @MainActor
    static func send(_ request: URLRequest, isDecision: Bool = false) async -> NativeAPI.Result {
        var request = request
        if let url = request.url {
            HTTPCookie.requestHeaderFields(with: await cookies(for: url)).forEach { request.setValue($1, forHTTPHeaderField: $0) }
        }
        request.httpShouldHandleCookies = false
        do {
            let (_, response) = try await URLSession.shared.data(for: request, delegate: NoRedirects())
            let http = response as? HTTPURLResponse
            let result = isDecision ? AppConfig.api.classifyDecision(http) : AppConfig.api.classify(http)
            log.info("\(request.httpMethod ?? "", privacy: .public) \(request.url?.path() ?? "", privacy: .public) → \(String(describing: result), privacy: .public)")
            return result
        } catch {
            log.error("\(request.url?.path() ?? "", privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            return .failed(nil)
        }
    }

    /// The web views' cookies for the host of `url` (its domain or a parent domain).
    @MainActor
    static func cookies(for url: URL) async -> [HTTPCookie] {
        let host = url.host() ?? ""
        return await WKWebsiteDataStore.default().httpCookieStore.allCookies().filter { cookieMatches(domain: $0.domain, host: host) }
    }

    /// Cloudflare's docs don't say whether `CF_Authorization` is a persistent cookie. If it arrives
    /// without an expiry, WebKit would drop it when the app quits and every launch would need a new login.
    /// Store it again with the expiry of the JWT it carries (`exp`), the Access session's end.
    @MainActor
    static func keepAccessCookie() async {
        let store = WKWebsiteDataStore.default().httpCookieStore
        for cookie in await store.allCookies() where cookie.name == "CF_Authorization" && cookie.expiresDate == nil {
            guard let expiry = jwtExpiry(cookie.value),
                  var properties = cookie.properties else { continue }
            properties[.expires] = expiry
            properties.removeValue(forKey: .discard)
            if let persistent = HTTPCookie(properties: properties) {
                await store.setCookie(persistent)
                log.info("CF_Authorization kept until \(expiry, privacy: .public)")
            }
        }
    }

    static func jwtExpiry(_ token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
