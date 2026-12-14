import FITReader
import Foundation
import Storage
import SwiftData
import Sync
import Testing
import LoopCore
@testable import Insights

private func raceRun(
    id: Int64,
    daysAgo offset: Int,
    distance: Double = 10_050,
    seconds: Double = 2_900,
    averageHR: Double? = 165,
    name: String = "Corrida 10K",
    workoutName: String? = nil,
    structure: WorkoutStructure? = nil,
    fitProcessed: Bool = true,
    anaerobic: Double? = 1.2,
    pr: Bool? = nil
) -> ActivityRecord {
    let day = daysAgo(offset)
    return ActivityRecord(
        activityId: id,
        typeKey: "running",
        name: name,
        start: noon(day),
        distance: distance,
        duration: seconds + 20,
        movingDuration: seconds,
        averageHR: averageHR,
        anaerobicTrainingEffect: anaerobic,
        pr: pr,
        fitProcessed: fitProcessed,
        localDay: day.iso,
        workoutName: workoutName,
        structureData: structure.flatMap { try? JSONEncoder().encode($0) }
    )
}

private func easyRuns(around distance: Double = 10_000, days: [Int] = [20, 30, 40], startingId: Int64 = 100, fitProcessed: Bool = true) -> [ActivityRecord] {
    days.enumerated().map { index, offset in
        raceRun(id: startingId + Int64(index), daysAgo: offset, distance: distance, seconds: distance * 0.36, averageHR: 140, name: "Corrida leve", fitProcessed: fitProcessed)
    }
}

private let freeRunLaps = WorkoutStructure(laps: [
    LapSummary(trigger: "distance", startOffset: 0, timerSeconds: 290, distance: 1_000),
    LapSummary(trigger: "distance", startOffset: 290, timerSeconds: 290, distance: 1_000),
])

private func kilometerLaps(_ paces: [Double]) -> WorkoutStructure {
    var offset = 0.0
    var laps: [LapSummary] = paces.map { pace in
        defer { offset += pace }
        return LapSummary(trigger: "distance", startOffset: offset, timerSeconds: pace, distance: 1_000)
    }
    laps.append(LapSummary(trigger: "session_end", startOffset: offset, timerSeconds: 30, distance: 50))
    return WorkoutStructure(laps: laps)
}

private let thresholdPrescription = WorkoutStructure(
    prescription: WorkoutPrescription(steps: [
        PrescribedStep(index: 0, intensity: .warmup, duration: .time(seconds: 900), target: .open),
        PrescribedStep(index: 1, intensity: .active, duration: .time(seconds: 600), target: .heartRateZone(4)),
    ]),
    laps: freeRunLaps.laps
)

private func threshold(_ heartRate: Int) -> ThresholdHistoryRecord {
    ThresholdHistoryRecord(sport: SyncConstants.fitThresholdSport, day: daysAgo(200).iso, heartRate: heartRate)
}

@Suite struct RaceDetectionTests {
    @Test func detectsFastUnstructuredRunAtRaceDistance() throws {
        let race = raceRun(id: 1, daysAgo: 5, pr: true)
        let fastOffDistance = raceRun(id: 2, daysAgo: 6, distance: 8_000, seconds: 2_300)
        let context = try makeContext(easyRuns() + [race, fastOffDistance])

        let candidates = try raceCandidates(in: context, today: fixtureToday)

        #expect(candidates.map(\.activityId) == [1])
        let candidate = try #require(candidates.first)
        #expect(candidate.day == daysAgo(5))
        #expect(candidate.name == "Corrida 10K")
        #expect(candidate.distance == 10_050)
        #expect(candidate.seconds == 2_920)
        #expect(candidate.averageHeartRate == 165)
        #expect(candidate.isPR)
    }

    @Test func ignoresStructuredWorkouts() throws {
        let named = raceRun(id: 1, daysAgo: 5, workoutName: "Limiar 3x10")
        let structured = raceRun(id: 2, daysAgo: 6, structure: thresholdPrescription)
        let context = try makeContext(easyRuns() + [named, structured])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func freeRunWithLapsIsStillCandidate() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, structure: freeRunLaps)])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func ignoresPrescribedRunWithoutWorkoutName() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, structure: thresholdPrescription)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func baselineCountsFreeRunsWithLaps() throws {
        let laps = easyRuns().map { run in
            run.structureData = try? JSONEncoder().encode(freeRunLaps)
            return run
        }
        let context = try makeContext(laps + [raceRun(id: 1, daysAgo: 5)])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func baselineIncludesRunsWithoutFIT() throws {
        let context = try makeContext(easyRuns(fitProcessed: false) + [raceRun(id: 1, daysAgo: 5)])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func ignoresUnprocessedRuns() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, fitProcessed: false)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func ignoresIntervalsWithoutGarminWorkout() throws {
        let intervals = kilometerLaps([240, 330, 240, 330, 240, 330, 240, 330, 240, 330])
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, structure: intervals, anaerobic: 0.4)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func steadyLapsCountAsContinuousDespiteAnaerobicEffect() throws {
        let steady = kilometerLaps([292, 288, 290, 291, 289, 290, 287, 290, 292, 289])
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, structure: steady, anaerobic: 2.4)])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func withoutEnoughLapsFallsBackToAnaerobicEffect() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, structure: freeRunLaps, anaerobic: 3.1)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func smallBaselineFallsBackToThresholdAndLowHeartRateIsNotAsked() throws {
        let context = try makeContext([threshold(170)] + easyRuns(days: [20, 30]) + [raceRun(id: 1, daysAgo: 5, averageHR: 150)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func smallBaselineFallsBackToThresholdAndHighHeartRateIsAsked() throws {
        let context = try makeContext([threshold(170)] + easyRuns(days: [20, 30]) + [raceRun(id: 1, daysAgo: 5, averageHR: 162)])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func usesThresholdWhenNoBaseline() throws {
        let hard = raceRun(id: 1, daysAgo: 5, distance: 21_100, seconds: 6_300, averageHR: 153)
        let easy = raceRun(id: 2, daysAgo: 60, distance: 5_000, seconds: 1_500, averageHR: 140)
        let context = try makeContext([threshold(160), hard, easy])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func slightlyFasterThanBaselineIsNotAsked() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5, seconds: 3_510)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func withoutBaselineHeartRateBelowThresholdFractionIsNotAsked() throws {
        let steady = raceRun(id: 1, daysAgo: 5, distance: 21_100, seconds: 6_300, averageHR: 150)
        let easy = raceRun(id: 2, daysAgo: 60, distance: 5_000, seconds: 1_500, averageHR: 140)
        let context = try makeContext([threshold(160), steady, easy])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func withoutBaselineOrThresholdNothingIsAsked() throws {
        let context = try makeContext([raceRun(id: 1, daysAgo: 5, averageHR: 180)])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func candidatesComeMostRecentFirstWithinOneYear() throws {
        let context = try makeContext([
            threshold(160),
            raceRun(id: 1, daysAgo: 300, distance: 5_000, seconds: 1_200),
            raceRun(id: 2, daysAgo: 10, distance: 42_195, seconds: 14_400),
            raceRun(id: 3, daysAgo: 400, distance: 10_000),
        ])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [2, 1])
    }

    @Test func declinedStaysHiddenAfterResync() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5)])

        try declineRace(activityId: 1, in: context)
        let original = try #require(try context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == 1 })).first)
        context.delete(original)
        context.insert(raceRun(id: 1, daysAgo: 5))
        try context.save()

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
        let decisions = try context.fetch(FetchDescriptor<RaceDecisionRecord>())
        #expect(decisions.map(\.raceDecision) == [.notRace])
    }

    @Test func confirmCreatesCompletedRace() throws {
        let context = try makeContext(easyRuns(around: 21_000) + [raceRun(id: 1, daysAgo: 5, distance: 21_300, seconds: 6_000, name: "Meia da cidade")])
        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])

        try confirmRace(activityId: 1, in: context)

        let races = try context.fetch(FetchDescriptor<RaceRecord>())
        let race = try #require(races.first)
        #expect(races.count == 1)
        #expect(race.name == "Meia da cidade")
        #expect(race.day == daysAgo(5).iso)
        #expect(race.distance == 21_097.5)
        #expect(race.priorityLevel == .c)
        #expect(race.goalSeconds == nil)
        #expect(race.resultActivityId == 1)
        #expect(try context.fetch(FetchDescriptor<RaceDecisionRecord>()).map(\.raceDecision) == [.race])
        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func confirmUnknownActivityRecordsNothing() throws {
        let context = try makeContext(easyRuns())

        try confirmRace(activityId: 999, in: context)

        #expect(try context.fetch(FetchDescriptor<RaceRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<RaceDecisionRecord>()).isEmpty)
    }

    @Test func confirmOnRaceDayLinksRegisteredRace() throws {
        let registered = RaceRecord(name: "10 km da cidade", day: fixtureToday.iso, distance: 10_000, goalSeconds: 2_700, priority: .a)
        let other = RaceRecord(name: "5 km", day: fixtureToday.iso, distance: 5_000)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 0), registered, other])
        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])

        try confirmRace(activityId: 1, in: context)

        let races = try context.fetch(FetchDescriptor<RaceRecord>())
        #expect(races.count == 2)
        #expect(registered.resultActivityId == 1)
        #expect(registered.priorityLevel == .a)
        #expect(registered.goalSeconds == 2_700)
        #expect(other.resultActivityId == nil)
        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
        try autoLinkRaces(in: context, today: fixtureToday.adding(days: 1))
        #expect(try context.fetch(FetchDescriptor<RaceRecord>()).count == 2)
    }

    @Test func confirmLinksClosestRegisteredRaceOfTheDay() throws {
        let far = RaceRecord(name: "10 km A", day: daysAgo(5).iso, distance: 9_800)
        let near = RaceRecord(name: "10 km B", day: daysAgo(5).iso, distance: 10_000)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), far, near])

        try confirmRace(activityId: 1, in: context)

        #expect(try context.fetch(FetchDescriptor<RaceRecord>()).count == 2)
        #expect(near.resultActivityId == 1)
        #expect(far.resultActivityId == nil)
    }

    @Test func confirmIgnoresManuallyUnlinkedRace() throws {
        let unlinked = RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000, manuallyUnlinked: true)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 0), unlinked])

        try confirmRace(activityId: 1, in: context)

        let races = try context.fetch(FetchDescriptor<RaceRecord>())
        #expect(races.count == 2)
        #expect(unlinked.resultActivityId == nil)
        #expect(races.filter { $0.resultActivityId == 1 }.map(\.priorityLevel) == [.c])
    }

    @Test func confirmIgnoresRegisteredRaceOutsideDistanceTolerance() throws {
        let half = RaceRecord(name: "Meia", day: fixtureToday.iso, distance: 21_097.5)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 0), half])

        try confirmRace(activityId: 1, in: context)

        let races = try context.fetch(FetchDescriptor<RaceRecord>())
        #expect(races.count == 2)
        #expect(half.resultActivityId == nil)
        #expect(races.filter { $0.resultActivityId == 1 }.map(\.distance) == [10_000])
    }

    @Test func deletingConfirmedRaceDoesNotAskAgain() throws {
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5)])

        try confirmRace(activityId: 1, in: context)
        try context.fetch(FetchDescriptor<RaceRecord>()).forEach(context.delete)
        try context.save()

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func registeredRaceLinkedToActivityIsNotAsked() throws {
        let linked = RaceRecord(name: "10 km", day: daysAgo(5).iso, distance: 10_000, resultActivityId: 1)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), linked])

        #expect(try raceCandidates(in: context, today: fixtureToday).isEmpty)
    }

    @Test func autoLinkPicksClosestDistance() throws {
        let race = RaceRecord(name: "10 km", day: daysAgo(3).iso, distance: 10_000)
        let manual = RaceRecord(name: "Meia", day: daysAgo(3).iso, distance: 10_000, resultActivityId: 99)
        let upcoming = RaceRecord(name: "Hoje", day: fixtureToday.iso, distance: 10_000)
        let context = try makeContext([
            race, manual, upcoming,
            raceRun(id: 1, daysAgo: 3, distance: 9_700),
            raceRun(id: 2, daysAgo: 3, distance: 10_100),
            raceRun(id: 3, daysAgo: 3, distance: 10_500),
            raceRun(id: 4, daysAgo: 0, distance: 10_000),
        ])

        try autoLinkRaces(in: context, today: fixtureToday)

        #expect(race.resultActivityId == 2)
        #expect(manual.resultActivityId == 99)
        #expect(upcoming.resultActivityId == nil)
    }

    @Test func autoLinkSkipsRunsOutsideTolerance() throws {
        let race = RaceRecord(name: "10 km", day: daysAgo(3).iso, distance: 10_000)
        let context = try makeContext([race, raceRun(id: 1, daysAgo: 3, distance: 10_500)])

        try autoLinkRaces(in: context, today: fixtureToday)

        #expect(race.resultActivityId == nil)
    }

    @Test func autoLinkRespectsManualUnlink() throws {
        let race = RaceRecord(name: "10 km", day: daysAgo(3).iso, distance: 10_000, manuallyUnlinked: true)
        let context = try makeContext([race, raceRun(id: 1, daysAgo: 3, distance: 10_000)])

        try autoLinkRaces(in: context, today: fixtureToday)

        #expect(race.resultActivityId == nil)
    }
}

@Suite struct RaceTombstoneTests {
    @Test func tombstonedDecisionDoesNotHideCandidate() throws {
        let decision = RaceDecisionRecord(activityId: 1, decision: .notRace, deletedAt: .now)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), decision])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func tombstonedRaceLinkDoesNotHideCandidate() throws {
        let deleted = RaceRecord(name: "10 km", day: daysAgo(5).iso, distance: 10_000, resultActivityId: 1, deletedAt: .now)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), deleted])

        #expect(try raceCandidates(in: context, today: fixtureToday).map(\.activityId) == [1])
    }

    @Test func confirmSkipsTombstonedRaceAndRevivesDecision() throws {
        let deleted = RaceRecord(name: "10 km apagada", day: fixtureToday.iso, distance: 10_000, deletedAt: .now)
        let old = Date(timeIntervalSince1970: 1_000)
        let decision = RaceDecisionRecord(activityId: 1, decision: .notRace, updatedAt: old, deletedAt: old)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 0), deleted, decision])

        try confirmRace(activityId: 1, in: context)

        #expect(deleted.resultActivityId == nil)
        let live = try context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))
        #expect(live.map(\.resultActivityId) == [1])
        #expect(decision.raceDecision == .race)
        #expect(decision.deletedAt == nil)
        #expect(decision.updatedAt > old)
    }

    @Test func confirmLinksAgainWhenOnlyTombstoneHadTheActivity() throws {
        let deleted = RaceRecord(name: "10 km apagada", day: daysAgo(5).iso, distance: 10_000, resultActivityId: 1, deletedAt: .now)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), deleted])

        try confirmRace(activityId: 1, in: context)

        let live = try context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))
        #expect(live.map(\.resultActivityId) == [1])
    }

    @Test func declineStampsUpdatedAt() throws {
        let old = Date(timeIntervalSince1970: 1_000)
        let decision = RaceDecisionRecord(activityId: 1, decision: .race, updatedAt: old)
        let context = try makeContext(easyRuns() + [raceRun(id: 1, daysAgo: 5), decision])

        try declineRace(activityId: 1, in: context)

        #expect(decision.raceDecision == .notRace)
        #expect(decision.updatedAt > old)
    }

    @Test func autoLinkSkipsTombstonedRace() throws {
        let deleted = RaceRecord(name: "10 km", day: daysAgo(3).iso, distance: 10_000, deletedAt: .now)
        let context = try makeContext([deleted, raceRun(id: 1, daysAgo: 3, distance: 10_000)])

        try autoLinkRaces(in: context, today: fixtureToday)

        #expect(deleted.resultActivityId == nil)
    }

    @Test func targetRaceIgnoresTombstone() throws {
        let deleted = race(name: "A apagada", inDays: 10, priority: .a)
        deleted.deletedAt = .now
        let kept = race(name: "B viva", inDays: 20, priority: .b)
        let context = try makeContext([deleted, kept])

        #expect(try targetRace(in: context, today: fixtureToday)?.name == "B viva")
    }

    @Test func freezeEveTargetsSkipsTombstone() throws {
        let deleted = race(name: "Amanhã apagada", inDays: 1, goal: 1_400)
        deleted.deletedAt = .now
        let context = try makeContext(improvingRuns() + [deleted])

        try freezeEveTargets(in: context, today: fixtureToday)

        #expect(deleted.frozenTargetSeconds == nil)
    }
}

@Suite struct RaceIndexTests {
    @Test func recognizesRunOnRaceDayIncludingToday() throws {
        let race = RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000, goalSeconds: 2_400)
        let context = try makeContext([race, raceRun(id: 1, daysAgo: 0, distance: 9_830)])

        let index = try raceIndex(in: context)
        let run = try #require(try context.fetch(FetchDescriptor<ActivityRecord>()).first)

        #expect(index.race(for: run)?.id == race.id)
        #expect(index.race(for: run)?.targetSeconds == 2_400)
        #expect(race.resultActivityId == nil)
    }

    @Test func raceDayNeedsDistanceWithinTenPercent() throws {
        let context = try makeContext([
            RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000),
            raceRun(id: 1, daysAgo: 0, distance: 3_000),
            raceRun(id: 2, daysAgo: 0, distance: 8_900),
        ])

        let index = try raceIndex(in: context)

        #expect(try context.fetch(FetchDescriptor<ActivityRecord>()).allSatisfy { !index.isRace($0) })
    }

    @Test func manuallyUnlinkedRaceDoesNotRecognizeTheDay() throws {
        let context = try makeContext([
            RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000, manuallyUnlinked: true),
            raceRun(id: 1, daysAgo: 0, distance: 10_000),
        ])

        let index = try raceIndex(in: context)

        #expect(try !index.isRace(#require(try context.fetch(FetchDescriptor<ActivityRecord>()).first)))
    }

    @Test func linkedResultUsesFrozenTargetAndItsStrategy() throws {
        let race = RaceRecord(name: "10 km", day: daysAgo(30).iso, distance: 10_000, goalSeconds: 2_500, resultActivityId: 7, frozenTargetSeconds: 2_400)
        let context = try makeContext([race, raceRun(id: 7, daysAgo: 30, distance: 10_400)])

        let target = try #require(try raceIndex(in: context).results[7])

        #expect(target.targetSeconds == 2_400)
        #expect(target.strategyPaces.count == 10)
        #expect(abs(target.strategyPaces.values.reduce(0, +) - 2_400) < 1)
    }
}
