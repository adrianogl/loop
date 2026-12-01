import Foundation
import GarminAPI
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import Insights

@Suite struct WatchRunTests {
    private let day = Day(year: 2026, month: 12, day: 2)
    private let zone = TimeZone(identifier: "America/Sao_Paulo")!

    private func input(
        _ steps: [PlannedStep], intervals: Bool, course: CourseAdjustment? = nil, forecast: [WatchRunHour] = [],
        heat: WatchRunHeatBasis = WatchRunHeatBasis(hour: 7), title: String = "", workout: TrainerWorkout? = nil
    ) -> WatchRunInput {
        WatchRunInput(day: day, title: title, workout: workout, steps: steps, intervals: intervals, course: course, forecast: forecast, heat: heat, timeZone: zone)
    }

    private func warmup() -> PlannedStep {
        PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 330, slowest: 345))
    }

    private func target(_ start: Double, _ meters: Double, _ terrain: CourseTerrain, shift: Double) -> CourseTarget {
        CourseTarget(startMeters: start, meters: meters, terrain: terrain, grade: 0, lap: 1, paceShift: shift)
    }

    @Test func longRunWithCourseKeepsPiecesInOneStage() throws {
        let steps = [
            warmup(),
            PlannedStep(kind: .active, meters: 4_000, target: .pace(fastest: 310, slowest: 320)),
            PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 300, slowest: 310)),
            PlannedStep(kind: .active, meters: 5_000, target: .pace(fastest: 295, slowest: 305)),
        ]
        let course = CourseAdjustment(targets: [
            target(0, 3_000, .flat, shift: 0), target(3_000, 4_000, .climb, shift: 10),
            target(7_000, 3_000, .flat, shift: 0), target(10_000, 5_000, .descent, shift: -5),
        ])

        let plan = try #require(WatchRun.plan(input(steps, intervals: false, course: course)))

        #expect(plan.total == 15_000)
        #expect(plan.steps.map(\.kind) == [.warmup, .steady, .steady, .steady])
        #expect(plan.steps.map(\.terrain) == [.flat, .climb, .flat, .descent])
        #expect(plan.steps.map(\.ring) == [0, 1, 1, 1])
        #expect(plan.ring == [WatchRunSegment(kind: .stage, meters: 3_000), WatchRunSegment(kind: .stage, meters: 12_000)])
        #expect(plan.steps[1].row == [1, 4_000, 0, 320, 310, 1, 1, 0, 0, 1, 0])
        #expect(plan.steps[0].heat == false)
    }

    @Test func thresholdBlocksWithJogsAreStages() throws {
        let block = PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 250, slowest: 256))
        let jog = PlannedStep(kind: .recovery, meters: 400)
        let steps = [warmup(), block, jog, block, jog, block]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false)))

        #expect(plan.ring.map(\.kind) == [.stage, .stage, .jog, .stage, .jog, .stage])
        #expect(plan.ring.map(\.meters) == [3_000, 3_000, 400, 3_000, 400, 3_000])
        #expect(plan.steps.map(\.ring) == [0, 1, 2, 3, 4, 5])
        #expect(plan.steps.map(\.kind) == [.warmup, .steady, .recovery, .steady, .recovery, .steady])
        #expect(plan.total == 12_800)
    }

    @Test func thresholdSeriesWithRestKeepsBlocksApart() throws {
        let series = PlannedStep(kind: .other, repeats: 3, children: [
            PlannedStep(kind: .active, meters: 2_000, target: .pace(fastest: 245, slowest: 251)),
            PlannedStep(kind: .rest, seconds: 120),
        ])
        let workout = TrainerWorkout(
            day: day, kind: .threshold, title: "Limiar", totalMeters: 9_000,
            steps: [TrainerStep(kind: .work, repeats: 3, meters: 2_000, restSeconds: 120, method: .cruiseIntervals)], rationale: ""
        )

        let intervals = WatchRun.isIntervals(workout: workout, steps: [warmup(), series])
        let plan = try #require(WatchRun.plan(input([warmup(), series], intervals: intervals)))

        #expect(intervals == false)
        #expect(plan.steps.map(\.ring) == [0, 1, -1, 2, -1, 3, -1])
        #expect(plan.ring.map(\.meters) == [3_000, 2_000, 2_000, 2_000])
        #expect(plan.steps.filter { $0.kind == .steady }.map(\.rep) == [1, 2, 3])
    }

    @Test func fiveByOneKilometerWithTimedRest() throws {
        let series = PlannedStep(kind: .other, repeats: 5, children: [
            PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 240, slowest: 246)),
            PlannedStep(kind: .rest, seconds: 150),
        ])
        let workout = TrainerWorkout(
            day: day, kind: .vo2max, title: "VO2", totalMeters: 8_000,
            steps: [TrainerStep(kind: .work, repeats: 5, meters: 1_000, restSeconds: 150, method: .intervals)], rationale: ""
        )

        let intervals = WatchRun.isIntervals(workout: workout, steps: [warmup(), series])
        let plan = try #require(WatchRun.plan(input([warmup(), series], intervals: intervals)))

        #expect(intervals)
        #expect(plan.steps.count == 11)
        #expect(plan.total == 8_000)
        #expect(plan.ring == Array(repeating: WatchRunSegment(kind: .interval, meters: 1_000), count: 5))
        let tiros = plan.steps.filter { $0.kind == .interval }
        #expect(tiros.map(\.rep) == [1, 2, 3, 4, 5])
        #expect(tiros.map(\.reps) == [5, 5, 5, 5, 5])
        #expect(tiros.map(\.ring) == [0, 1, 2, 3, 4])
        #expect(plan.steps[2].row == [3, 0, 150, 0, 0, -1, 0, 0, 0, 0, 0])
        #expect(plan.steps[0].ring == -1)
    }

    @Test func stridesStayOutOfTheRing() throws {
        let strides = PlannedStep(kind: .other, repeats: 4, children: [
            PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 200, slowest: 210)),
            PlannedStep(kind: .recovery, meters: 100),
        ])
        let series = PlannedStep(kind: .other, repeats: 2, children: [
            PlannedStep(kind: .active, meters: 1_500, target: .pace(fastest: 240, slowest: 246)),
            PlannedStep(kind: .rest, seconds: 180),
        ])

        let tiros = try #require(WatchRun.plan(input([warmup(), strides, series], intervals: true)))
        let easy = try #require(WatchRun.plan(input([warmup(), strides, PlannedStep(kind: .active, meters: 5_000)], intervals: false)))

        let stridesSteps = tiros.steps[1...8]
        #expect(stridesSteps.map(\.kind) == [.stride, .recovery, .stride, .recovery, .stride, .recovery, .stride, .recovery])
        #expect(stridesSteps.allSatisfy { $0.ring == -1 })
        #expect(stridesSteps.filter { $0.kind == .stride }.map(\.rep) == [1, 2, 3, 4])
        #expect(tiros.ring.map(\.meters) == [1_500, 1_500])
        #expect(tiros.total == 6_800)
        #expect(easy.ring.map(\.meters) == [3_000, 5_000])
        #expect(easy.steps.last?.ring == 1)
    }

    @Test func limits() {
        let many = PlannedStep(kind: .other, repeats: 41, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .rest, seconds: 60),
        ])
        let fortyTiros = PlannedStep(kind: .other, repeats: 40, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .rest, seconds: 60),
        ])

        #expect(WatchRun.plan(input([many], intervals: true)) == nil)
        #expect(WatchRun.plan(input([fortyTiros], intervals: true))?.ring.count == 40)
        #expect(WatchRun.plan(input([PlannedStep(kind: .active, meters: 50_001)], intervals: false)) == nil)
        #expect(WatchRun.plan(input([PlannedStep(kind: .active, seconds: 7_201)], intervals: false)) == nil)
        #expect(WatchRun.plan(input([], intervals: false)) == nil)
        let slow = WatchRun.plan(input([PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 880, slowest: 950))], intervals: false))
        #expect(slow?.steps.first.map { [$0.slow, $0.fast] } == [0, 0])
    }

    @Test func timedStepCountsEstimatedMeters() throws {
        let steps = [PlannedStep(kind: .active, seconds: 600, target: .pace(fastest: 290, slowest: 310))]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false)))

        #expect(plan.steps.first?.seconds == 600)
        #expect(plan.steps.first?.meters == 0)
        #expect(plan.ring == [WatchRunSegment(kind: .stage, meters: 2_000)])
        #expect(plan.total == 2_000)
    }

    @Test func heatIsZeroAtAppliedHourAndGrowsLaterInTheHeat() throws {
        let steps = [warmup(), PlannedStep(kind: .active, meters: 8_000, target: .pace(fastest: 295, slowest: 305))]
        let forecast = (5..<22).map { hour in
            WatchRunHour(hour: hour, temperature: 16 + Double(max(hour - 7, 0)) * 2, dewPoint: 14)
        }
        let morning = try #require(forecast.first { $0.hour == 7 })
        let applied = WeatherAdjustment.heatShare(temperature: morning.temperature, dewPoint: 14)

        let plan = try #require(WatchRun.plan(input(steps, intervals: false, forecast: forecast, heat: WatchRunHeatBasis(hour: 7, appliedShare: applied))))

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let seven = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 7)))
        #expect(plan.heat.count == 12)
        #expect(plan.heat.first == WatchRunHeat(epoch: Int(seven.timeIntervalSince1970), delta: 0))
        #expect(plan.heat.map(\.epoch) == (0..<12).map { Int(seven.timeIntervalSince1970) + $0 * 3_600 })
        #expect(try #require(plan.heat.first { $0.epoch == Int(seven.timeIntervalSince1970) + 6 * 3_600 }).delta > 0)
        #expect(plan.heat.allSatisfy { (-60...60).contains($0.delta) })
        #expect(plan.heat.map(\.delta).max() ?? 0 <= DayAdjustConstants.maximumSeconds)
    }

    @Test func heatBasisComesFromSentEntries() {
        let entries = DayAdjustEntries(
            day: day, hour: 6, origin: .usual, score: 55, temperature: 22, dewPoint: 18, radiation: nil, hotSessions: 2, heavyLegs: true,
            computedAt: .now
        )

        let basis = WatchRun.heatBasis(entries: entries, heatShare: 0.02, hour: 9)

        #expect(basis == WatchRunHeatBasis(hour: 6, appliedShare: 0.02, fixedSeconds: 9, hotSessions: 2))
        #expect(WatchRun.heatBasis(entries: nil, heatShare: nil, hour: 9) == WatchRunHeatBasis(hour: 9))
    }

    @Test func noPacedStepMeansNoHeatTable() throws {
        let forecast = [WatchRunHour(hour: 7, temperature: 30, dewPoint: 22)]

        let plan = try #require(WatchRun.plan(input([PlannedStep(kind: .active, meters: 5_000)], intervals: false, forecast: forecast)))

        #expect(plan.heat.isEmpty)
    }

    @Test func zonesComeFromTrainerStepsByPosition() throws {
        let workout = TrainerWorkout(
            day: day, kind: .vo2max, title: "VO2 9 km", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000),
                TrainerStep(kind: .work, repeats: 4, meters: 100, method: .strides),
                TrainerStep(kind: .recovery, repeats: 4, meters: 100, method: .strides),
                TrainerStep(kind: .work, repeats: 5, meters: 1_000, restSeconds: 150, method: .intervals),
            ],
            rationale: ""
        )
        let steps = [
            warmup(),
            PlannedStep(kind: .other, repeats: 4, children: [
                PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 200, slowest: 210)),
                PlannedStep(kind: .recovery, meters: 100),
            ]),
            PlannedStep(kind: .other, repeats: 5, children: [
                PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 240, slowest: 246)),
                PlannedStep(kind: .rest, seconds: 150),
            ]),
        ]

        let plan = try #require(WatchRun.plan(input(steps, intervals: true, workout: workout)))
        let plain = try #require(WatchRun.plan(input(steps, intervals: true)))

        #expect(plan.steps.map(\.zone) == [2] + Array(repeating: [5, 0], count: 4).flatMap { $0 } + Array(repeating: [5, 0], count: 5).flatMap { $0 })
        #expect(plan.steps[1].row.count == 11)
        #expect(plain.steps.allSatisfy { $0.zone == 0 })
        #expect(plan.label == "VO2")
    }

    @Test func coursePiecesKeepTheZoneOfTheirStep() throws {
        let workout = TrainerWorkout(
            day: day, kind: .long, title: "Longão 15 km", totalMeters: 15_000,
            steps: [TrainerStep(kind: .warmup, meters: 3_000), TrainerStep(kind: .steady, meters: 12_000, zone: 2)], rationale: ""
        )
        let steps = [
            warmup(),
            PlannedStep(kind: .active, meters: 4_000, target: .pace(fastest: 310, slowest: 320)),
            PlannedStep(kind: .active, meters: 8_000, target: .pace(fastest: 300, slowest: 310)),
        ]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false, workout: workout)))

        #expect(plan.steps.map(\.zone) == [2, 2, 2])
        #expect(plan.label == "LONGÃO")
    }

    @Test func labelFollowsTrainerKindOrGarminTitle() {
        func workout(_ kind: TrainerDayKind, method: TrainerMethod? = nil, variant: TrainerVariant? = nil) -> TrainerWorkout {
            TrainerWorkout(
                day: day, kind: kind, title: "", totalMeters: 8_000, steps: [TrainerStep(kind: .work, meters: 8_000, method: method)],
                rationale: "", variant: variant
            )
        }

        #expect(WatchRun.label(workout: workout(.long), title: "") == "LONGÃO")
        #expect(WatchRun.label(workout: workout(.long, variant: .progressiveLong), title: "") == "PROGRESSIVO")
        #expect(WatchRun.label(workout: workout(.easy), title: "") == "RODAGEM")
        #expect(WatchRun.label(workout: workout(.optionalEasy), title: "") == "REGENERATIVO")
        #expect(WatchRun.label(workout: workout(.threshold, method: .cruiseIntervals), title: "") == "LIMIAR")
        #expect(WatchRun.label(workout: workout(.threshold, method: .racePace), title: "") == "RITMO")
        #expect(WatchRun.label(workout: workout(.threshold, variant: .progressiveThreshold), title: "") == "PROGRESSIVO")
        #expect(WatchRun.label(workout: workout(.vo2max, method: .intervals), title: "") == "VO2")
        #expect(WatchRun.label(workout: workout(.vo2max, method: .goalPace), title: "") == "RITMO")
        #expect(WatchRun.label(workout: workout(.race), title: "") == "TREINO")
        #expect(WatchRun.label(workout: nil, title: "Longão 21 km") == "LONGÃO")
        #expect(WatchRun.label(workout: nil, title: "LIMIAR progressivo 10 km") == "PROGRESSIVO")
        #expect(WatchRun.label(workout: nil, title: "Rodagem leve") == "RODAGEM")
        #expect(WatchRun.label(workout: nil, title: "Ritmo de prova 12 km") == "RITMO")
        #expect(WatchRun.label(workout: nil, title: "Intervalado 6x800") == "TREINO")
        #expect(WatchRun.label(workout: nil, title: "") == "TREINO")
    }
}
