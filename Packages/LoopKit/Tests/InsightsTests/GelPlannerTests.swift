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

    private func plan(
        km: Double, pace: Double = 300, grams: Int = 25, stops: [Double] = [], isLong: Bool = true, fadeKm: Int? = nil
    ) -> GelPlan? {
        GelPlanner.plan(GelPlanInput(
            meters: km * 1_000, seconds: km * pace, stopMeters: stops, isLong: isLong,
            fade: fadeKm.map { GelFade(day: Day(year: 2026, month: 12, day: 13), km: $0) }, gramsPerGel: grams
        ))
    }

    @Test func approvedExampleHasThreeGels() throws {
        let plan = try #require(plan(km: 22))
        #expect(plan.gels.map(\.km) == [6, 12, 18])
        #expect(plan.gels.map(\.minutes) == [30, 60, 90])
        #expect(plan.totalGrams == 75)
        #expect(Int(plan.gramsPerHour.rounded()) == 41)
        #expect(plan.spacing == GelSpacing(minutes: 30, isSpread: false))
    }

    @Test(arguments: [(15, 30.0), (18, 30), (20, 30), (25, 30), (30, 35), (40, 45), (50, 60)])
    func intervalFollowsTheGramsRoundedDown(grams: Int, minutes: Double) {
        #expect(GelPlanner.intervalMinutes(grams: grams) == minutes)
    }

    @Test func gramsStayInsideTheAllowedRange() {
        #expect(GelPlanner.clamped(5) == 15)
        #expect(GelPlanner.clamped(80) == 50)
        #expect(GelPlanner.clamped(0) == 15)
    }

    @Test func smallerGelsKeepThirtyMinutesUntilTheDoseFallsShort() throws {
        let twenty = try #require(plan(km: 22, grams: 20))
        #expect(twenty.gels.map(\.km) == [6, 12, 18])
        #expect(twenty.totalGrams == 60)
        #expect(Int(twenty.gramsPerHour.rounded()) == 33)
        #expect(twenty.spacing == GelSpacing(minutes: 30, isSpread: false))
        let eighteen = try #require(plan(km: 22, grams: 18))
        #expect(eighteen.gels.map(\.km) == [6, 10, 15, 19])
        #expect(eighteen.totalGrams == 72)
        #expect(Int(eighteen.gramsPerHour.rounded()) == 39)
        #expect(eighteen.spacing == GelSpacing(minutes: 22, isSpread: true))
    }

    @Test(arguments: [(18.0, [6.0, 11, 15]), (20.0, [6.0, 12, 17]), (22.0, [6.0, 12, 18])] as [(Double, [Double])])
    func defaultGelCoversTheUsualLongs(km: Double, expected: [Double]) throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: km * 1_000, seconds: km * 300, isLong: true)))
        #expect(plan.gramsPerGel == 20)
        #expect(plan.gels.map(\.km) == expected)
        #expect(plan.gramsPerHour >= 30)
    }

    @Test func lowDoseAddsAGelAndSpreadsThem() throws {
        let plan = try #require(plan(km: 18, grams: 40))
        #expect(plan.gels.map(\.km) == [6, 15])
        #expect(plan.gels.map(\.minutes) == [30, 75])
        #expect(plan.spacing == GelSpacing(minutes: 45, isSpread: true))
        #expect(plan.gramsPerHour >= 30)
    }

    @Test func dosePaceAndWindowHoldForEveryRun() {
        for pace in stride(from: 180.0, through: 540, by: 15) {
            for minutes in 75...240 {
                for grams in 15...50 {
                    let km = Double(minutes) * 60 / pace
                    guard let plan = plan(km: km, pace: pace, grams: grams) else {
                        Issue.record("sem gel: \(minutes) min, \(grams) g, \(pace) s/km")
                        continue
                    }
                    let times = plan.gels.map { $0.km * pace / 60 }
                    let valid = plan.gramsPerHour >= 29.999 && plan.gramsPerHour <= 60.001
                        && times.allSatisfy { $0 >= 29.999 && $0 <= Double(minutes) - 14.999 }
                        && plan.gels.allSatisfy { $0.km == $0.km.rounded() }
                        && zip(plan.gels, plan.gels.dropFirst()).allSatisfy { $0.km < $1.km }
                    if !valid { Issue.record("\(minutes) min, \(grams) g, \(pace) s/km: \(plan.gels.map(\.km)), \(plan.gramsPerHour) g/h") }
                }
            }
        }
    }

    @Test func pausesAndFadeKeepTheDose() {
        for minutes in 75...180 {
            for grams in 15...50 {
                for stop in stride(from: 3_000.0, through: 20_000, by: 1_000) {
                    for fadeKm in [nil, 8, 12, 16, 20] as [Int?] {
                        let km = Double(minutes) / 5
                        guard let plan = plan(km: km, grams: grams, stops: [stop, stop + 5_000], fadeKm: fadeKm) else {
                            Issue.record("sem gel: \(minutes) min, \(grams) g")
                            continue
                        }
                        let valid = plan.gramsPerHour >= 29.999 && plan.gramsPerHour <= 60.001 && Set(plan.gels.map(\.km)).count == plan.gels.count
                            && plan.gels.allSatisfy { $0.km * 5 >= 29.999 && $0.km * 5 <= Double(minutes) - 14.999 }
                        if !valid { Issue.record("\(minutes) min, \(grams) g, pausa \(stop), queda \(fadeKm ?? 0): \(plan.gels.map(\.km))") }
                    }
                }
            }
        }
    }

    @Test func blocksLongPutsEachGelInThePauseBefore() throws {
        let input = try #require(GelPlanner.input(workout: blocksLong(), seconds: 20 * 296, fade: nil, gramsPerGel: 30))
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

    @Test func twoGelsNeverShareAPause() throws {
        let plan = try #require(plan(km: 14, pace: 420, grams: 15, stops: [5_000]))
        #expect(plan.gels.map(\.km) == [5, 7, 9, 11])
        #expect(plan.gels.map(\.inPause) == [true, false, false, false])
    }

    @Test func runUnderSeventyFiveMinutesHasNoGel() {
        #expect(plan(km: 12, pace: 350) == nil)
        #expect(plan(km: 12, isLong: false) == nil)
        #expect(plan(km: 15, isLong: false) != nil)
    }

    @Test func pauseMoreThanTwoKilometersBeforeIsIgnored() throws {
        let plan = try #require(plan(km: 22, stops: [9_000, 17_000]))
        #expect(plan.gels.map(\.km) == [6, 12, 17])
        #expect(plan.gels.map(\.inPause) == [false, false, true])
    }

    @Test func pauseBeforeThirtyMinutesIsSkipped() throws {
        let plan = try #require(plan(km: 20, pace: 390, stops: [4_000, 8_000]))
        #expect(plan.gels.map(\.km) == [5, 8, 14])
        #expect(plan.gels.allSatisfy { $0.minutes >= 30 })
    }

    @Test func fadeOfTheLastLongBringsTheClosestGelForward() throws {
        let plan = try #require(plan(km: 22, fadeKm: 13))
        #expect(plan.gels.map(\.km) == [6, 11, 18])
        #expect(plan.gels.map(\.movedByFade) == [false, true, false])
        #expect(plan.fade?.km == 13)
    }

    @Test func fadeGelUsesThePauseBefore() throws {
        let plan = try #require(plan(km: 22, stops: [10_000], fadeKm: 13))
        #expect(plan.gels.map(\.km) == [6, 10, 18])
        let fresh = try #require(self.plan(km: 22, stops: [15_000], fadeKm: 18))
        #expect(fresh.gels.map(\.km) == [6, 12, 15])
        #expect(fresh.gels[2].inPause && fresh.gels[2].movedByFade)
    }

    @Test func fadeThatDoesNotAdvanceAGelIsIgnored() throws {
        for km in [5, 6, 8, 14, 21] {
            let plan = try #require(plan(km: 22, fadeKm: km))
            #expect(plan.gels.map(\.km) == [6, 12, 18])
            #expect(plan.fade == nil)
        }
        #expect(plan(km: 22, isLong: false, fadeKm: 13)?.fade == nil)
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
        let input = try #require(GelPlanner.input(plan: plan, isLong: true, fade: nil, gramsPerGel: 30))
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
}
