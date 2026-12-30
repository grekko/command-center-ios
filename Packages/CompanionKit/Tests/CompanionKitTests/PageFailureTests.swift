import Testing
@testable import CompanionKit

struct PageFailureTests {
    @Test func missingPagesAreGone() {
        #expect(PageFailure(status: 404) == .gone)
        #expect(PageFailure(status: 410) == .gone)
    }

    @Test func noStatusAndTunnelAnswersAreUnreachable() {
        #expect(PageFailure(status: nil) == .unreachable(status: nil))
        for status in [502, 503, 504, 520, 525, 530] {
            #expect(PageFailure(status: status) == .unreachable(status: status))
        }
    }

    @Test func everyOtherStatusIsAServerError() {
        for status in [403, 500, 501, 505, 519, 531] {
            #expect(PageFailure(status: status) == .serverError(status: status))
        }
    }
}
