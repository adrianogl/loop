import Foundation
import Metrics
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Insights

@Suite struct StrategyTargetTests {
    private func outlook(today: Double?, goal: Double?) -> RaceOutlook {
        RaceOutlook(
            distance: 21_097.5,
            label: "21,1 km",
            today: today,
            yearAgo: nil,
            series: [],
            goalSeconds: goal,
            assessment: nil
        )
    }

    @Test func strategyUsesTodayThenGoal() throws {
        let prova = race(name: "Prova", inDays: 30, distance: 21_097.5, goal: 6_300)
        let context = try makeContext([prova])

        let fromToday = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)
        let fromGoal = try strategyTarget(race: prova, outlook: outlook(today: nil, goal: 6_300), today: fixtureToday, context: context)
        prova.goalSeconds = nil
        let none = try strategyTarget(race: prova, outlook: outlook(today: nil, goal: nil), today: fixtureToday, context: context)

        #expect(fromToday == StrategyTarget(seconds: 6_500, source: .todayPrediction, frozenOn: nil))
        #expect(fromGoal == StrategyTarget(seconds: 6_300, source: .goal, frozenOn: nil))
        #expect(none == nil)
    }

    @Test func strategyFreezesOnEve() throws {
        let prova = race(name: "Prova", inDays: 1, distance: 21_097.5, goal: 6_300)
        let context = try makeContext([prova])
        let raceDay = fixtureToday.adding(days: 1)

        let early = try strategyTarget(
            race: prova, outlook: outlook(today: 6_500, goal: 6_300),
            today: fixtureToday.adding(days: -1), context: context
        )
        #expect(early?.source == .todayPrediction)
        #expect(prova.frozenTargetSeconds == nil)

        let eve = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)
        let later = try strategyTarget(race: prova, outlook: outlook(today: 6_400, goal: 6_300), today: raceDay, context: context)

        #expect(eve == StrategyTarget(seconds: 6_500, source: .frozen, frozenOn: fixtureToday))
        #expect(later == StrategyTarget(seconds: 6_500, source: .frozen, frozenOn: fixtureToday))
        #expect(prova.frozenTargetSeconds == 6_500)
        #expect(prova.frozenTargetDay == fixtureToday.iso)
        #expect(!context.hasChanges)
    }

    @Test func strategyDoesNotWriteOnRaceDay() throws {
        let prova = race(name: "Prova", inDays: 0, distance: 21_097.5, goal: 6_300)
        let context = try makeContext([prova])

        let target = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)

        #expect(target == StrategyTarget(seconds: 6_500, source: .todayPrediction, frozenOn: nil))
        #expect(prova.frozenTargetSeconds == nil)
        #expect(prova.frozenTargetDay == nil)
    }

    @Test func strategyOnRaceDayDoesNotFreeze() throws {
        let prova = race(name: "Prova", inDays: 0, distance: 21_097.5, goal: 6_300)
        let context = try makeContext([prova])

        let live = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)
        #expect(live == StrategyTarget(seconds: 6_500, source: .todayPrediction, frozenOn: nil))
        #expect(prova.frozenTargetSeconds == nil)
        #expect(prova.frozenTargetDay == nil)
        #expect(!context.hasChanges)

        prova.frozenTargetSeconds = 6_400
        prova.frozenTargetDay = fixtureToday.adding(days: -1).iso
        let frozen = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)
        #expect(frozen == StrategyTarget(seconds: 6_400, source: .frozen, frozenOn: fixtureToday.adding(days: -1)))
    }

    @Test func freezeEveTargetsOnEveOnly() throws {
        var models: [any PersistentModel] = improvingRuns()
        let eve = race(name: "Amanhã", inDays: 1, goal: 1_400)
        let raceToday = race(name: "Hoje", inDays: 0, goal: 1_400)
        let later = race(name: "Depois", inDays: 2, goal: 1_400)
        let frozen = race(name: "Já congelada", inDays: 1, goal: 1_400)
        frozen.frozenTargetSeconds = 1_234
        frozen.frozenTargetDay = fixtureToday.adding(days: -1).iso
        models += [eve, raceToday, later, frozen]
        let context = try makeContext(models)
        let efforts = try raceEfforts(context: context, today: fixtureToday)
        let expected = raceOutlook(distance: 5_000, goalSeconds: 1_400, efforts: efforts, today: fixtureToday)
        let prediction = try #require(expected.today)

        try freezeEveTargets(in: context, today: fixtureToday)

        #expect(eve.frozenTargetSeconds == prediction)
        #expect(eve.frozenTargetDay == fixtureToday.iso)
        #expect(raceToday.frozenTargetSeconds == nil)
        #expect(later.frozenTargetSeconds == nil)
        #expect(frozen.frozenTargetSeconds == 1_234)
        #expect(!context.hasChanges)
    }

    @Test func strategyDoesNotFreezeAfterRace() throws {
        let prova = race(name: "Prova", inDays: -3, distance: 21_097.5, goal: 6_300)
        let context = try makeContext([prova])

        let target = try strategyTarget(race: prova, outlook: outlook(today: 6_500, goal: 6_300), today: fixtureToday, context: context)

        #expect(target?.source == .todayPrediction)
        #expect(prova.frozenTargetSeconds == nil)
    }

    @Test func outlookForSpecificRaceMatchesTargetOutlook() throws {
        var models: [any PersistentModel] = improvingRuns()
        models.append(race(name: "Prova", inDays: 30, goal: 1_400))
        let context = try makeContext(models)

        let target = try raceOutlook(context: context, today: fixtureToday)
        let efforts = try raceEfforts(context: context, today: fixtureToday)
        let specific = raceOutlook(distance: 5_000, goalSeconds: 1_400, efforts: efforts, today: fixtureToday)

        #expect(specific.today == target.today)
        #expect(specific.assessment == target.assessment)
    }
}
