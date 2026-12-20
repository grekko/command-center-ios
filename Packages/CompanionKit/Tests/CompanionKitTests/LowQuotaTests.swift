import Foundation
import Testing
@testable import CompanionKit

struct LowQuotaTests {
    @Test func onOnlyForTheExactAttribute() {
        #expect(LowQuota.isOn(message: ["lowQuota": "on"]) == true)
        #expect(LowQuota.isOn(message: ["lowQuota": ""]) == false)  // nav.main without the attribute
        #expect(LowQuota.isOn(message: ["lowQuota": "off"]) == false)
        #expect(LowQuota.isOn(message: ["lowQuota": "ON"]) == false)
    }

    @Test func aPageWithoutNavigationChangesNothing() {
        #expect(LowQuota.isOn(message: ["lowQuota": NSNull()]) == nil)
        #expect(LowQuota.isOn(message: ["tabs": []]) == nil)
        #expect(LowQuota.isOn(message: "on") == nil)
    }
}
