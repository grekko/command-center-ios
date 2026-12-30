/// Why a page failed to load, from the HTTP status Hotwire reports (nil: no answer at all). Spec SB-9.
public enum PageFailure: Equatable, Sendable {
    case gone
    case serverError(status: Int)
    /// With a status: Cloudflare answered, the Mac or its tunnel did not.
    case unreachable(status: Int?)

    public init(status: Int?) {
        switch status {
        case nil: self = .unreachable(status: nil)
        case 404?, 410?: self = .gone
        case let s? where (502...504).contains(s) || (520...530).contains(s): self = .unreachable(status: s)
        case let s?: self = .serverError(status: s)
        }
    }
}
