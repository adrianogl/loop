import Testing
import TrainingCore
@testable import loop

@Suite struct RunTimeTextTests {
    @Test func minutesRoundOutward() {
        #expect(RunTimeText.range(RunTimeRange(fastest: 3_270, slowest: 3_435)) == "54–58 min")
    }

    @Test func hoursUseTheShortFormat() {
        #expect(RunTimeText.range(RunTimeRange(fastest: 6_300, slowest: 6_840)) == "1h45–1h54")
        #expect(RunTimeText.range(RunTimeRange(fastest: 3_480, slowest: 3_700)) == "58 min–1h02")
    }

    @Test func sameMinuteShowsOneValue() {
        #expect(RunTimeText.range(RunTimeRange(fastest: 2_400, slowest: 2_400)) == "40 min")
    }

    @Test func approximateGetsThePrefix() {
        #expect(RunTimeText.range(RunTimeRange(fastest: 2_880, slowest: 3_120, approximate: true)) == "≈ 48–52 min")
    }

    @Test func stepDurationUsesSecondsOrMinutes() {
        #expect(RunTimeText.duration(meters: 100, paceLow: 220, paceHigh: 226, repeated: true) == "22–23 s cada")
        #expect(RunTimeText.duration(meters: 10_400, paceLow: 290, paceHigh: 304, repeated: false) == "50–53 min")
        #expect(RunTimeText.duration(meters: 2_000, paceLow: 250, paceHigh: 256, repeated: true) == "8:20–8:32 cada")
        #expect(RunTimeText.duration(meters: 400, paceLow: 225, paceHigh: 235, repeated: true) == "1:30–1:34 cada")
        #expect(RunTimeText.duration(meters: 250, paceLow: 236, paceHigh: 250, repeated: true) == "0:59–1:03 cada")
        #expect(RunTimeText.duration(meters: 3_000, paceLow: 250, paceHigh: 256, repeated: false) == "12–13 min")
        #expect(RunTimeText.duration(meters: 3_000, paceLow: nil, paceHigh: nil, repeated: false) == nil)
    }

    @Test func stepShowsClockEach() {
        #expect(RunTimeText.step(RunTimeRange(fastest: 100, slowest: 104), repeated: true) == "1:40–1:44 cada")
    }
}
