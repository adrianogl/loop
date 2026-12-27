import Foundation
import Insights
import LoopCore
import Narrative
import Testing
@testable import loop

@Suite struct EvolutionSummaryTextTests {
    @Test func headlineEndsWithPeriod() {
        #expect(EvolutionSummaryText.headlinePrimary("Você está melhorando") == "Você está melhorando.")
        #expect(EvolutionSummaryText.headlinePrimary("Estável.") == "Estável.")
    }

    @Test func strengthAverageIgnoresTheCurrentWeek() {
        let start = Day(iso: "2026-11-16")!
        let weeks = [2, 1, 0, 0, 1, 0].enumerated().map { EvolutionStrengthWeek(start: start.adding(days: $0 * 7), count: $1) }
        #expect(EvolutionStrengthWeek.average(weeks) == 0.8)
        #expect(EvolutionStrengthWeek.average([]) == 0)
        #expect(EvolutionSummaryText.sessions(0.8) == "0,8")
        #expect(EvolutionSummaryText.sessions(2) == "2")
    }

    @Test func achievementsCaptionWithoutChallenge() {
        #expect(EvolutionSummaryText.achievementsCaption(challenge: nil) == "selos")
    }

    @Test func verdictTitleFollowsThePeriod() {
        func facts(_ verdict: OverallVerdict, total: Int = 6) -> OverallFacts {
            OverallFacts(verdict: verdict, improved: 0, worsened: 0, total: total, goalGapSeconds: nil)
        }
        #expect(EvolutionText.verdictTitle(facts(.better), period: .plan) == "Melhor que no início do plano")
        #expect(EvolutionText.verdictTitle(facts(.worse), period: .oneYear) == "Pior que há 1 ano")
        #expect(EvolutionText.verdictTitle(facts(.stable), period: .sixMonths) == "Estável em 6 meses")
        #expect(EvolutionText.verdictTitle(facts(.stable, total: 0), period: .plan) == "Sem histórico para comparar")
    }

    @Test func zoneScaleGrowsOnlyWhenNeeded() {
        #expect(EvolutionZoneScale.fitting([15, 36]).marks == [0, 10, 20, 30, 40])
        #expect(EvolutionZoneScale.fitting([52]).marks == [0, 20, 40, 60])
        #expect(EvolutionZoneScale.fitting([61]).maximum == 80)
        #expect(EvolutionZoneScale.fitting([95]).marks == [0, 25, 50, 75, 100])
    }

    @Test func weeklyVolumeComparesWithClosedWeeks() {
        let today = Day(iso: "2026-12-22")!
        let kilometers = Dictionary(uniqueKeysWithValues: [("2026-12-08", 50.0), ("2026-12-15", 70), ("2026-12-21", 11)].map { (Day(iso: $0.0)!, $0.1) })
        let volume = EvolutionVolumeBuilder.make(kilometers: kilometers, windowStart: Day(iso: "2026-12-07")!, period: .plan, today: today)
        #expect(volume.weekly.bars.map(\.kilometers) == [50, 70, 11])
        #expect(volume.weekly.average == 60)
        #expect(volume.weekly.recent == 11)
        #expect(volume.monthly.recent == 131)
        #expect(EvolutionSummaryText.barValue(11, planned: 73) == "11/73 km")
    }

    @Test func evolutionRouteRoundTripsThroughCodable() throws {
        let routes: [EvolutionRoute] = [.metric(.vo2max), .running, .achievements, .strength]
        let data = try JSONEncoder().encode(routes)
        #expect(try JSONDecoder().decode([EvolutionRoute].self, from: data) == routes)
    }

    @Test func wholeHistoryKeepsTheFirstWeekAndMonth() {
        let firstRun = Day(iso: "2026-12-16")!
        #expect(EvolutionVolumeBuilder.firstWeek(windowStart: firstRun, period: .all) == Day(iso: "2026-12-14")!)
        #expect(EvolutionVolumeBuilder.firstMonth(windowStart: firstRun, period: .all) == Day(iso: "2026-12-01")!)
        #expect(EvolutionVolumeBuilder.firstWeek(windowStart: firstRun, period: .sixMonths) == Day(iso: "2026-12-21")!)
    }

    @Test func raceWithoutGoalUsesTheOpenGoalOfTheSameDistance() {
        let today = Day(iso: "2026-12-22")!
        let goal = GoalSnapshot(
            id: UUID(), kind: .time, distanceKm: 21.0975, targetSeconds: 5_940, deadline: nil, paceSecondsPerKm: nil,
            progress: .time(TimeGoalProgress(todaySeconds: 6_000, gapSeconds: 60, achievedOn: nil))
        )
        let outlook = RaceOutlook(distance: 21_097.5, label: "21,1 km", today: 6_000, yearAgo: nil, series: [], goalSeconds: nil, assessment: nil)
        let distances = EvolutionDistances.make(EvolutionDistanceSource(
            outlook: outlook, raceDay: today.adding(days: 30), racePoints: [], raceEvents: [], cards: [:], goals: [goal], records: [], today: today
        ))
        #expect(distances.map(\.target) == [5_940])
    }
}
