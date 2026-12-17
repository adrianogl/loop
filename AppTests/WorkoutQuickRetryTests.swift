import Foundation
import Testing
@testable import loop

@Suite struct WorkoutQuickRetryTests {
    @Test func retriesWhileBackgroundTimeRemains() {
        #expect(WorkoutQuickRetry.shouldRetry(attempt: 0, remaining: 28))
    }

    @Test func stopsWhenBackgroundTimeIsShort() {
        #expect(!WorkoutQuickRetry.shouldRetry(attempt: 0, remaining: 11))
    }

    @Test func retriesTwiceAfterASlowFirstSyncInThirtySeconds() {
        let delay = Double(WorkoutNoticeConstants.quickRetryDelay.components.seconds)
        let afterFirst: TimeInterval = 30 - 8
        #expect(WorkoutQuickRetry.shouldRetry(attempt: 0, remaining: afterFirst))
        #expect(WorkoutQuickRetry.shouldRetry(attempt: 1, remaining: afterFirst - delay - 3))
    }

    @Test func stopsAfterTheAttemptLimitEvenInForeground() {
        #expect(WorkoutQuickRetry.shouldRetry(attempt: WorkoutNoticeConstants.quickRetryLimit - 1, remaining: .greatestFiniteMagnitude))
        #expect(!WorkoutQuickRetry.shouldRetry(attempt: WorkoutNoticeConstants.quickRetryLimit, remaining: .greatestFiniteMagnitude))
    }
}
