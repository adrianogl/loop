import FITReader
import Foundation
import LoopCore
import Storage
import SwiftData
import Testing
@testable import Insights

private func effort(_ index: Int, pace: Double, heartRate: Double = 150) -> SameEffortRun {
    SameEffortRun(activityId: Int64(index), day: daysAgo(100 - index), pace: pace, heartRate: heartRate)
}

private let relation = 22.0

private func sameForm(_ index: Int, pace: Double, noise: Double = 0) -> SameEffortRun {
    effort(index, pace: pace, heartRate: 150 + relation * (1_000 / pace - 1_000 / 300) + noise)
}

private func wobble(_ index: Int) -> Double { [3.0, -2, 1, -4, 4, -1, 2, -3][index % 8] }

private func progress(_ kind: SameEffortKind, _ runs: [SameEffortRun]) -> SameEffortProgress {
    sameEffortProgress(kind, runs: runs, beatsPerSpeed: relation)
}

private func alternating(_ count: Int, _ center: Double, from start: Int = 0) -> [SameEffortRun] {
    (0..<count).map { effort(start + $0, pace: center + ($0.isMultiple(of: 2) ? 4 : -4)) }
}

private func workout(
    id: Int64, daysAgo offset: Int, name: String?, pace: Double, heartRate: Int, km: Double = 8, samples: [FITSample]? = nil
) -> ActivityRecord {
    let step = PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: km * 1_000), target: .open)
    let lap = LapSummary(
        stepIndex: 0, intensity: .active, startOffset: 0, timerSeconds: pace * km, distance: km * 1_000,
        avgSpeed: 1_000 / pace, avgHeartRate: heartRate
    )
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: [step]), laps: [lap])
    let day = daysAgo(offset)
    return ActivityRecord(
        activityId: id, typeKey: "running", start: noon(day), distance: km * 1_000, duration: km * pace,
        samplesData: samples.map { try! JSONEncoder().encode($0) }, localDay: day.iso, workoutName: name, structureData: try! JSONEncoder().encode(structure)
    )
}

private func longRun(id: Int64, daysAgo offset: Int, km: Double = 16, warmup: Int = 150, start: Int = 150, end: Int, endSpeed: Double = 3.5, name: String = "Longão") -> ActivityRecord {
    let speed = 3.5
    let samples = stride(from: 0.0, to: km * 1_000, by: speed * 5).map { meters in
        FITSample(t: meters / speed, heartRate: meters < 3_000 ? warmup : meters < 9_000 ? start : end, speed: meters < 9_000 ? speed : endSpeed, distance: meters)
    }
    let day = daysAgo(offset)
    return ActivityRecord(
        activityId: id, typeKey: "running", start: noon(day), distance: km * 1_000, duration: km * 1_000 / speed,
        samplesData: try! JSONEncoder().encode(samples), localDay: day.iso, workoutName: name
    )
}

@Suite struct SameEffortTests {
    @Test func clearGainIsFaster() throws {
        let result = progress(.easy, alternating(8, 308) + alternating(8, 292, from: 8))

        #expect(result.verdict == .faster)
        #expect(abs(try #require(result.before) - 308) < 0.001)
        #expect(abs(try #require(result.now) - 292) < 0.001)
        #expect(try #require(result.chance) >= 0.9)
        #expect(result.trend.count == 9)
        #expect(result.referenceHeartRate == 150)
    }

    @Test func clearLossIsSlower() {
        #expect(progress(.easy, alternating(8, 292) + alternating(8, 308, from: 8)).verdict == .slower)
    }

    @Test func changeInsideTheDailyVariationIsUnclear() {
        let result = progress(.threshold, alternating(6, 252) + alternating(6, 250, from: 6))

        #expect(result.verdict == .unclear)
    }

    @Test func consistentChangeBelowOnePercentOfTheHeartRateIsUnclear() {
        let runs = (0..<8).map { effort($0, pace: 300, heartRate: 151) } + (8..<16).map { effort($0, pace: 300, heartRate: 150) }
        #expect(progress(.easy, runs).verdict == .unclear)
    }

    @Test func samePaceWithLowerHeartRateIsFaster() throws {
        let runs = (0..<8).map { effort($0, pace: 300, heartRate: 156) } + (8..<16).map { effort($0, pace: 300, heartRate: 150) }
        let result = progress(.easy, runs)
        #expect(result.verdict == .faster)
        #expect(abs(try #require(result.now) - 300) < 0.001)
        #expect(abs(try #require(result.before) - 1_000 / (1_000 / 300 - 6 / relation)) < 0.001)
    }

    @Test(arguments: [280.0, 290, 310, 320]) func changingOnlyThePaceIsNotAChangeOfForm(pace: Double) {
        let runs = (0..<8).map { sameForm($0, pace: 300, noise: wobble($0)) } + (8..<16).map { sameForm($0, pace: pace, noise: wobble($0)) }
        #expect(progress(.easy, runs).verdict == .unclear)
    }

    @Test func relationComesFromTheRunnersOwnWorkouts() throws {
        let runs = (0..<16).map { sameForm($0, pace: $0.isMultiple(of: 2) ? 300 : 250, noise: wobble($0 / 2)) }
        #expect(abs(try #require(beatsPerSpeed(runs)) - relation) < 0.001)
    }

    @Test func workoutsAtTheSamePaceCannotMeasureTheRelation() {
        let runs = (0..<16).map { effort($0, pace: 300 + Double($0 % 2), heartRate: 150 + wobble($0 / 2)) }
        #expect(beatsPerSpeed(runs) == nil)
        let result = sameEffortProgress(.easy, runs: runs, beatsPerSpeed: nil)
        #expect(result.verdict == .insufficient)
        #expect(result.missingRuns == 0)
        #expect(result.now == nil)
    }

    @Test func groupsNeverShareARun() {
        let short = progress(.easy, alternating(15, 300))
        #expect(short.verdict == .insufficient)
        #expect(short.missingRuns == 1)
        #expect(short.before == nil)
        #expect(short.now != nil)

        let tiny = progress(.easy, alternating(3, 300))
        #expect(tiny.now == nil)
        #expect(tiny.trend.isEmpty)
    }

    @Test func chanceMatchesTheStudentDistribution() {
        let before = [100.0, 102, 98, 100]
        let now = [97.0, 99, 95, 97]
        #expect(abs(dropChance(from: before, to: now, smallest: 1) - 0.9330) < 0.001)
        #expect(dropChance(from: now, to: before, smallest: 1) < 0.05)
    }

    @Test func reportGroupsRunsByWorkout() throws {
        let models: [ActivityRecord] = [
            workout(id: 1, daysAgo: 20, name: "Rodagem leve", pace: 300, heartRate: 150),
            workout(id: 2, daysAgo: 18, name: "Corrida fácil", pace: 300, heartRate: 150, km: 16),
            workout(id: 3, daysAgo: 16, name: "Limiar 1 × 8 km", pace: 250, heartRate: 163),
            workout(id: 4, daysAgo: 14, name: "Ritmo de maratona", pace: 265, heartRate: 158),
            workout(id: 5, daysAgo: 12, name: "Tiros de 1 km", pace: 230, heartRate: 170),
            workout(id: 6, daysAgo: 10, name: nil, pace: 300, heartRate: 150),
            workout(id: 7, daysAgo: 300, name: "Rodagem leve", pace: 320, heartRate: 150),
        ]
        let context = try makeContext(models)

        let report = try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths)

        #expect(report[.easy]?.runs.map(\.activityId) == [1, 2])
        #expect(report[.threshold]?.runs.map(\.activityId) == [3])
        #expect(report.endurance == nil)
        #expect(report[.easy]?.runs.first?.pace == 300)
        #expect(report[.easy]?.runs.first?.heartRate == 150)
    }

    @Test func firstMinuteOfTheBlockStaysOutOfTheHeartRate() throws {
        let samples = stride(from: 0.0, to: 2_000, by: 5).map { FITSample(t: $0, heartRate: $0 < 60 ? 120 : 165, speed: 4, distance: $0 * 4) }
        let context = try makeContext([workout(id: 303, daysAgo: 5, name: "Limiar", pace: 250, heartRate: 162, samples: samples)])
        let report = try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths)
        #expect(report[.threshold]?.runs.first?.heartRate == 165)
        #expect(report[.threshold]?.runs.first?.pace == 250)
    }

    @Test func racesStayOut() throws {
        let context = try makeContext([
            longRun(id: 1, daysAgo: 5, km: 21.1, end: 150),
            race(name: "Meia", inDays: -5, distance: 21_100),
        ])
        #expect(try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths).endurance == nil)
    }

    @Test func easyRunWithTheDistanceOfARegisteredRaceStillCounts() throws {
        let context = try makeContext([
            workout(id: 1, daysAgo: 5, name: "Corrida fácil", pace: 300, heartRate: 150, km: 10),
            race(name: "10 km", inDays: 30, distance: 10_000),
        ])
        let report = try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths)
        #expect(report[.easy]?.runs.map(\.activityId) == [1])
    }

    @Test func enduranceIgnoresTheWarmupAndUsesTheLastFourLongRuns() throws {
        let context = try makeContext([
            longRun(id: 1, daysAgo: 40, end: 170),
            longRun(id: 2, daysAgo: 30, warmup: 110, end: 150),
            longRun(id: 3, daysAgo: 20, end: 153),
            longRun(id: 4, daysAgo: 10, km: 20, end: 153),
            longRun(id: 5, daysAgo: 3, end: 156),
            longRun(id: 6, daysAgo: 1, km: 12, end: 180),
        ])

        let endurance = try #require(try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths).endurance)

        #expect(endurance.runs.map(\.activityId) == [1, 2, 3, 4, 5])
        #expect(abs(endurance.runs[1].percent) < 0.001)
        let typical = try #require(endurance.typical)
        #expect(abs(typical - 1.9608) < 0.001)
        #expect(endurance.holds == true)
    }

    @Test func fasterFinishDoesNotHideTheFade() throws {
        let relationRuns = (0..<8).flatMap { index -> [ActivityRecord] in
            [
                workout(id: Int64(100 + index), daysAgo: 60 + index, name: "Rodagem", pace: 1_000 / 3.5, heartRate: 150),
                workout(id: Int64(200 + index), daysAgo: 40 + index, name: "Limiar", pace: 250, heartRate: 161),
            ]
        }
        let steady = longRun(id: 301, daysAgo: 9, end: 158)
        let progressive = longRun(id: 302, daysAgo: 2, end: 169, endSpeed: 4)
        let context = try makeContext(relationRuns + [steady, progressive])

        let runs = try #require(try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths).endurance).runs

        #expect(abs(runs[0].percent - 5.063) < 0.01)
        #expect(abs(runs[1].percent - runs[0].percent) < 0.01)
    }

    @Test func enduranceWaitsForFourLongRuns() throws {
        let context = try makeContext([longRun(id: 1, daysAgo: 9, end: 150), longRun(id: 2, daysAgo: 2, end: 150)])
        let endurance = try #require(try sameEffortReport(context: context, today: fixtureToday, period: .sixMonths).endurance)
        #expect(endurance.typical == nil)
        #expect(endurance.missingRuns == 2)
    }

    @Test func fadeAboveFivePercentDoesNotHold() {
        let runs = (0..<4).map {
            LongRunFade(activityId: Int64($0), day: daysAgo($0), startPace: 290, startHeartRate: 150, endPace: 290, endHeartRate: 160, percent: 6)
        }
        #expect(longRunEndurance(runs).holds == false)
    }
}
