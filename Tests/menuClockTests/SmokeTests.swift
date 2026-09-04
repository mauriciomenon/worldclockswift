import Testing
@testable import menuClockCore

struct SmokeTests {
    @Test func smoke() {
        #expect(CoreInfo.name == "menuClock")
    }
}
