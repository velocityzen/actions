import ActionsTest
import Foundation
import Testing

@Test func passes() {
    #expect(one() == 1)
}

// Fails where the workflow asks it to, to see swift-test show the failure.
@Test func failsWhenAsked() {
    if ProcessInfo.processInfo.environment["TEST_PACKAGE_FAIL"] != nil {
        #expect(one() == 2, "one isn't two")
    }
}
