import Foundation
import GarminAPI
@testable import Insights
import LoopCore
import Testing

@Suite struct GelPlannerTests {
    private let day = Day(year: 2026, month: 12, day: 20)

    private func blocksLong() -> TrainerWorkout {
        let rest = TrainerStep(kind: .recovery, meters: 0, restSeconds: 60)
        return TrainerWorkout(
            day: day, kind: .long, title: "Longão", totalMeters: 20_000,
            steps: [
                TrainerStep(kind: .steady, meters: 2_000, paceLow: 300, paceHigh: 310),
                TrainerStep(kind: .steady, meters: 5_000, paceLow: 286, paceHigh: 296),
                rest,
                TrainerStep(kind: .steady, meters: 2_000, paceLow: 300, paceHigh: 310),
                TrainerStep(kind: .steady, meters: 5_000, paceLow: 286, paceHigh: 296),
                rest,
                TrainerStep(kind: .steady, meters: 2_000, paceLow: 300, paceHigh: 310),
                TrainerStep(kind: .steady, meters: 4_000, paceLow: 286, paceHigh: 296),
            ],
            rationale: ""
        )
    }

    @Test func blocksLongPutsEachGelInThePauseBefore() throws {
        let input = try #require(GelPlanner.input(workout: blocksLong(), seconds: 20 * 296, fade: nil))
        #expect(input.stopMeters == [7_000, 14_000])
        let plan = try #require(GelPlanner.plan(input))
        #expect(plan.gels.map(\.km) == [7, 14])
        #expect(plan.gels.allSatisfy { $0.inPause })
        #expect(plan.gels.map(\.minutes) == [35, 69])
        #expect(plan.blocks == [
            GelRouteBlock(startMeters: 2_000, endMeters: 7_000),
            GelRouteBlock(startMeters: 9_000, endMeters: 14_000),
            GelRouteBlock(startMeters: 16_000, endMeters: 20_000),
        ])
        #expect(plan.movedGel == nil)
    }

    @Test func shortContinuousRunHasNoGel() {
        let input = GelPlanInput(meters: 12_000, seconds: 70 * 60, isLong: false)
        #expect(GelPlanner.plan(input) == nil)
    }

    @Test func continuousRunUsesTheKilometerOfTheTime() throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, isLong: false)))
        #expect(plan.gels.map(\.km) == [8, 16])
        #expect(plan.gels.map(\.minutes) == [40, 80])
        #expect(plan.gels.allSatisfy { !$0.inPause })
        #expect(plan.blocks.isEmpty)
    }

    @Test func fadeOfTheLastLongBringsTheClosestGelForward() throws {
        let fade = GelFade(day: Day(year: 2026, month: 12, day: 13), km: 14)
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, isLong: true, fade: fade)))
        #expect(plan.gels.map(\.km) == [8, 12])
        #expect(plan.gels.map(\.movedByFade) == [false, true])
        #expect(plan.gels[1].minutes == 60)
        #expect(plan.fade == fade)
    }

    @Test func fadeAfterTheGelKeepsIt() throws {
        let fade = GelFade(day: Day(year: 2026, month: 12, day: 13), km: 19)
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, isLong: true, fade: fade)))
        #expect(plan.gels.map(\.km) == [8, 16])
        #expect(plan.fade == nil)
    }

    @Test func gelInTheLastFifteenMinutesIsDropped() throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 18_000, seconds: 18 * 300, isLong: true)))
        #expect(plan.gels.map(\.km) == [8])
    }

    @Test func pauseMoreThanTwoKilometersBeforeIsIgnored() throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, stopMeters: [5_000, 15_000], isLong: true)))
        #expect(plan.gels.map(\.km) == [8, 15])
        #expect(plan.gels.map(\.inPause) == [false, true])
    }

    @Test func plannedWorkoutReadsThePausesFromTheRestSteps() throws {
        let plan = PlannedWorkout(
            id: 1, day: day.iso, title: "Longão", estimatedSeconds: 20 * 296, estimatedMeters: 20_000,
            steps: [
                PlannedStep(kind: .active, meters: 7_000),
                PlannedStep(kind: .rest, seconds: 60),
                PlannedStep(kind: .active, meters: 7_000),
                PlannedStep(kind: .rest, seconds: 60),
                PlannedStep(kind: .active, meters: 6_000),
            ]
        )
        let input = try #require(GelPlanner.input(plan: plan, isLong: true, fade: nil))
        #expect(input.stopMeters == [7_000, 14_000])
        #expect(GelPlanner.plan(input)?.gels.map(\.km) == [7, 14])
    }

    @Test func lastLongFadeUsesTheLatestLongBeforeTheDay() {
        let history = TrainerHistory(runs: [
            TrainerRun(activityId: 1, day: Day(year: 2026, month: 12, day: 6), meters: 18_000, seconds: 5_400, kind: .long, fadeKm: 12),
            TrainerRun(activityId: 2, day: Day(year: 2026, month: 12, day: 13), meters: 19_000, seconds: 5_700, kind: .long, fadeKm: 14),
            TrainerRun(activityId: 3, day: Day(year: 2026, month: 12, day: 16), meters: 8_000, seconds: 2_400, kind: .easy, fadeKm: 5),
        ])
        #expect(GelPlanner.lastLongFade(history, before: day) == GelFade(day: Day(year: 2026, month: 12, day: 13), km: 14))
        #expect(GelPlanner.lastLongFade(history, before: Day(year: 2026, month: 12, day: 13))?.km == 12)
    }

    @Test func shortLongHasNoGel() {
        #expect(GelPlanner.plan(GelPlanInput(meters: 12_000, seconds: 60 * 60, isLong: true)) == nil)
    }

    @Test func earlyFadeIsIgnored() throws {
        let fade = GelFade(day: Day(year: 2026, month: 12, day: 12), km: 5)
        let input = try #require(GelPlanner.input(workout: blocksLong(), seconds: 20 * 296, fade: fade))
        let plan = try #require(GelPlanner.plan(input))
        #expect(plan.gels.map(\.km) == [7, 14])
        #expect(plan.fade == nil)
        #expect(plan.movedGel == nil)
    }

    @Test func lateFadeFollowsThePauseRule() throws {
        let fade = GelFade(day: Day(year: 2026, month: 12, day: 12), km: 16)
        let input = try #require(GelPlanner.input(workout: blocksLong(), seconds: 20 * 296, fade: fade))
        let blocks = try #require(GelPlanner.plan(input))
        #expect(blocks.gels.map(\.km) == [7, 14])
        let continuous = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, isLong: true, fade: fade)))
        #expect(continuous.gels.map(\.km) == [8, 14])
        #expect(continuous.gels.map(\.movedByFade) == [false, true])
        let paused = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 300, stopMeters: [13_000], isLong: true, fade: fade)))
        #expect(paused.gels.map(\.km) == [8, 13])
        #expect(paused.gels[1].inPause && paused.gels[1].movedByFade)
    }

    @Test func movedGelStaysAtThirtyMinutes() throws {
        let fade = GelFade(day: Day(year: 2026, month: 12, day: 12), km: 6)
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 14_000, seconds: 14 * 420, isLong: true, fade: fade)))
        #expect(plan.gels.map(\.km) == [5, 11])
        #expect(plan.gels[0].movedByFade)
        #expect(plan.gels[0].minutes >= 30)
    }

    @Test func pauseBeforeThirtyMinutesIsSkipped() throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 390, stopMeters: [4_000, 11_000], isLong: true)))
        #expect(plan.gels.map(\.km) == [6, 11])
        #expect(plan.gels.map(\.inPause) == [false, true])
        #expect(plan.gels.allSatisfy { $0.minutes >= 30 })
    }
}
