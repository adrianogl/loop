import Foundation
import Metrics
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Reports

private let today = Day(iso: "2026-11-08")!

private func session(_ daysAgo: Int, pace: Double, km: Double = 6, blocks: Int = 1, blockMeters: Double? = nil) -> TrainingSession {
    TrainingSession(
        day: today.adding(days: -daysAgo),
        work: WorkPace(seconds: pace * km, meters: km * 1_000, blocks: blocks, longestBlockMeters: blockMeters)
    )
}

private let nineWeeks = [248.0, 245, 250, 240, 244, 246, 252, 242, 200].enumerated().map { session(2 + $0 * 7, pace: $1) }

@Suite struct TrainingEffortTests {
    @Test func thresholdUsesMedianOfLastEightDatedAtTheLatest() throws {
        let effort = try #require(trainingEffort(TrainingEffortConstants.threshold, sessions: nineWeeks, today: today))
        #expect(effort == Effort(distance: 10_000, seconds: (245.5 - 8) * 10, day: today.adding(days: -2), kind: .threshold))
    }

    @Test func fractionedThresholdCountsFiveSecondsSlower() throws {
        let continuous = session(2, pace: 245, km: 9, blocks: 3, blockMeters: 3_000)
        let fractioned = session(2, pace: 240, km: 9, blocks: 9, blockMeters: 1_000)
        let rule = TrainingEffortConstants.threshold
        #expect(thresholdWorkPace([fractioned], on: today) == 245)
        #expect(trainingEffort(rule, sessions: [fractioned], today: today) == trainingEffort(rule, sessions: [continuous], today: today))
    }

    @Test func intervalBlocksKeepTheirOwnPace() throws {
        let effort = try #require(trainingEffort(TrainingEffortConstants.interval, sessions: [session(3, pace: 230, km: 5, blocks: 5, blockMeters: 1_000)], today: today))
        #expect(effort.seconds == (230 + 4) * 5)
    }

    @Test func intervalAddsFourSecondsAtFiveKilometers() throws {
        let sessions = [session(3, pace: 233, km: 3), session(10, pace: 228, km: 4)]
        let effort = try #require(trainingEffort(TrainingEffortConstants.interval, sessions: sessions, today: today))
        #expect(effort == Effort(distance: 5_000, seconds: (230.5 + 4) * 5, day: today.adding(days: -3), kind: .interval))
    }

    @Test func thresholdNeedsFiveKilometersOfActiveBlocks() {
        #expect(trainingEffort(TrainingEffortConstants.threshold, sessions: [session(2, pace: 248, km: 4.9)], today: today) == nil)
        #expect(trainingEffort(TrainingEffortConstants.interval, sessions: [session(2, pace: 230, km: 2.9)], today: today) == nil)
    }

    @Test func sessionsOlderThanOneHundredFiftyDaysAreIgnored() throws {
        let sessions = [session(151, pace: 200), session(60, pace: 250)]
        let effort = try #require(trainingEffort(TrainingEffortConstants.threshold, sessions: sessions, today: today))
        #expect(effort.seconds == 2_420 && effort.day == today.adding(days: -60))
        #expect(trainingEffort(TrainingEffortConstants.threshold, sessions: [session(151, pace: 200)], today: today) == nil)
    }

    @Test func referencePredictionsFollowTheThresholdAndIntervalEfforts() throws {
        let threshold = try #require(trainingEffort(TrainingEffortConstants.threshold, sessions: [session(2, pace: 248), session(9, pace: 245), session(16, pace: 250), session(23, pace: 240)], today: today))
        let interval = try #require(trainingEffort(TrainingEffortConstants.interval, sessions: [session(3, pace: 233, km: 3), session(10, pace: 228, km: 4)], today: today))
        let tenK = try #require(predict(distance: 10_000, efforts: [threshold, interval], on: today))
        let fiveK = try #require(predict(distance: 5_000, efforts: [threshold, interval], on: today))
        let half = try #require(predict(distance: 21_097.5, efforts: [threshold, interval], on: today))
        #expect(abs(tenK - 2_385) < 5)
        #expect(abs(fiveK - 1_155) < 5)
        #expect(abs(half - 5_262) < 5)
    }

    @Test func thresholdWorkPaceIsTheMedianOfTheLastEightSessionsUpToTheDay() {
        #expect(thresholdWorkPace(nineWeeks, on: today) == 245.5)
        #expect(thresholdWorkPace(nineWeeks, on: today.adding(days: -50)) == 221)
        #expect(thresholdWorkPace(nineWeeks, on: today.adding(days: -60)) == nil)
    }

    @Test func thresholdRaceSecondsTakesTheTenKilometerEffortToTheRaceDistance() {
        #expect(thresholdRaceSeconds(workPace: 246, raceDistance: 10_000) == 2_380)
        #expect(abs(thresholdRaceSeconds(workPace: 246, raceDistance: 21_097.5) - 2_380 * pow(2.10975, 1.06)) < 1e-6)
    }

    @Test func historyMatchesTheEffortKnownOnEachDay() throws {
        let sessions = [session(330, pace: 262), session(200, pace: 258), session(120, pace: 255), session(112, pace: 251), session(40, pace: 240), session(9, pace: 249), session(2, pace: 247)]
        let history = trainingEffortHistory(TrainingEffortConstants.threshold, sessions: sessions, today: today)
        let first = today.adding(days: -340)

        let series = Dictionary(uniqueKeysWithValues: predictionSeries(distance: 10_000, efforts: history, from: first, to: today))
        for offset in 0...340 {
            let day = first.adding(days: offset)
            let known = trainingEffort(TrainingEffortConstants.threshold, sessions: sessions, today: day)
            #expect(series[day] == known.flatMap { predict(distance: 10_000, efforts: [$0], on: day) }, "\(day.iso)")
            #expect(predict(distance: 10_000, efforts: history, on: day) == series[day], "\(day.iso)")
        }
        #expect(series[today] != series[today.adding(days: -40)])
    }

    @Test func futureSessionsStayOutOfTheHistory() {
        let history = trainingEffortHistory(TrainingEffortConstants.threshold, sessions: [session(-1, pace: 230), session(5, pace: 250)], today: today)
        #expect(history.map(\.day) == [today.adding(days: -5)])
    }

}
