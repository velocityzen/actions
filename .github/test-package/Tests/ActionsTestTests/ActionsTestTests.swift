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

// Skipped where the workflow asks, to see xcode-test fail on a skip unless
// allow-skipped is "true".
@Test(.disabled(if: ProcessInfo.processInfo.environment["TEST_PACKAGE_SKIP"] != nil))
func skippedWhenAsked() {
    #expect(one() == 1)
}
