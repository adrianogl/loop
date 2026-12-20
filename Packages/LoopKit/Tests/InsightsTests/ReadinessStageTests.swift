import Testing
import Metrics
@testable import Insights

@Suite struct ReadinessStageTests {
    private let baseline = HRVBaseline(lowUpper: 35, balancedLow: 42, balancedUpper: 55)

    private func input(hrv: Double? = 50, sleep: Double? = 80, battery: Double? = 80) -> ReadinessInput {
        ReadinessInput(hrvLastNight: hrv, hrvBaseline: baseline, sleepScore: sleep, bodyBatteryMorningMax: battery, acuteChronic: 1.05)
    }

    @Test func nothingFromTheNightIsWaiting() {
        let result = readinessStage(today: nil, yesterday: input(), fromYesterday: true, missingNight: false, hour: 6)
        #expect(result.stage == .waiting)
        #expect(result.pending == [.hrv, .sleep])
    }

    @Test func missingNightWinsOverWaiting() {
        let result = readinessStage(today: nil, yesterday: input(), fromYesterday: true, missingNight: true, hour: 10)
        #expect(result.stage == .missingNight)
    }

    @Test func onlySleepBeforeTenIsPreviewWaitingForHRV() {
        let result = readinessStage(today: input(hrv: nil), yesterday: input(), fromYesterday: false, missingNight: false, hour: 7)
        #expect(result.stage == .preview)
        #expect(result.pending == [.hrv])
    }

    @Test func onlyHRVBeforeTenIsPreviewWaitingForSleep() {
        let result = readinessStage(today: input(sleep: nil, battery: nil), yesterday: input(), fromYesterday: false, missingNight: false, hour: 7)
        #expect(result.stage == .preview)
        #expect(result.pending == [.sleep])
    }

    @Test func previewTurnsFinalAtTen() {
        let result = readinessStage(today: input(hrv: nil), yesterday: input(), fromYesterday: false, missingNight: false, hour: 10)
        #expect(result.stage == .final)
        #expect(result.pending.isEmpty)
    }

    @Test func factorTheWatchNeverSendsDoesNotHoldTheNote() {
        let result = readinessStage(today: input(hrv: nil), yesterday: input(hrv: nil), fromYesterday: false, missingNight: false, hour: 7)
        #expect(result.stage == .final)
    }

    @Test func completeNightIsFinal() {
        let result = readinessStage(today: input(), yesterday: input(), fromYesterday: false, missingNight: false, hour: 6)
        #expect(result.stage == .final)
    }

    @Test func noDataAtAllIsUnavailable() {
        let result = readinessStage(today: nil, yesterday: nil, fromYesterday: false, missingNight: false, hour: 8)
        #expect(result.stage == .unavailable)
    }
}
