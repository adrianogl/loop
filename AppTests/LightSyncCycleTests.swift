import Testing
@testable import loop

@Suite struct LightSyncCycleTests {
    @Test func postSyncRunsWhenAnEarlierAttemptSucceededAndTheLastFailed() {
        var cycle = LightSyncCycle()
        cycle.record(ran: true, finished: true)
        cycle.record(ran: true, finished: false)
        let closed = cycle.close()
        #expect(closed.ran && closed.succeeded)
        #expect(cycle == LightSyncCycle())
    }

    @Test func noSuccessfulAttemptSkipsThePostSyncButKeepsTheTail() {
        var cycle = LightSyncCycle()
        cycle.record(ran: true, finished: false)
        let closed = cycle.close()
        #expect(closed.ran && !closed.succeeded)
    }

    @Test func attemptThatDidNotRunIsIgnored() {
        var cycle = LightSyncCycle()
        cycle.record(ran: false, finished: true)
        #expect(!cycle.close().ran)
    }
}
