import Foundation
import GarminAPI
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct WatchRunTests {
    private let day = Day(year: 2026, month: 12, day: 2)

    private func input(
        _ steps: [PlannedStep], intervals: Bool, course: CourseAdjustment? = nil, title: String = "", workout: TrainerWorkout? = nil
    ) -> WatchRunInput {
        WatchRunInput(day: day, title: title, workout: workout, steps: steps, intervals: intervals, course: course)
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
        #expect(plan.steps.map(\.block) == [0, 1, 1, 1])
        #expect(plan.blocks == [
            WatchRunBlock(kind: .warmup, meters: 3_000, slow: 345, fast: 330, reps: 0, name: "Aquec. 3 km"),
            WatchRunBlock(kind: .steady, meters: 12_000, slow: 310, fast: 300, reps: 0, name: "Treino 12 km"),
        ])
        #expect(plan.steps[1].row == [1, 4_000, 0, 320, 310, 1, 1, 0, 0, 0, 0])
    }

    @Test func thresholdBlocksWithJogsAreStages() throws {
        let block = PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 250, slowest: 256))
        let jog = PlannedStep(kind: .recovery, meters: 400)
        let steps = [warmup(), block, jog, block, jog, block]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false)))

        #expect(plan.blocks.map(\.kind) == [.warmup, .steady, .jog, .steady, .jog, .steady])
        #expect(plan.blocks.map(\.meters) == [3_000, 3_000, 400, 3_000, 400, 3_000])
        #expect(plan.blocks.map(\.name) == ["Aquec. 3 km", "Treino 3 km", "Trote 400 m", "Treino 3 km", "Trote 400 m", "Treino 3 km"])
        #expect(plan.steps.map(\.block) == [0, 1, 2, 3, 4, 5])
        #expect(plan.steps.map(\.kind) == [.warmup, .steady, .recovery, .steady, .recovery, .steady])
        #expect(plan.total == 12_800)
    }

    @Test func thresholdSeriesWithRestIsOneSeriesBlock() throws {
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
        #expect(plan.steps.map(\.block) == [0, 1, 1, 1, 1, 1, 1])
        #expect(plan.blocks.map(\.meters) == [3_000, 6_000])
        #expect(plan.blocks.map(\.name) == ["Aquec. 3 km", "3 × 2 km"])
        #expect(plan.blocks.map(\.reps) == [0, 3])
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
        #expect(plan.blocks == [
            WatchRunBlock(kind: .warmup, meters: 3_000, slow: 345, fast: 330, reps: 0, name: "Aquec. 3 km"),
            WatchRunBlock(kind: .series, meters: 5_000, slow: 246, fast: 240, reps: 5, name: "5 × 1 km"),
        ])
        let tiros = plan.steps.filter { $0.kind == .interval }
        #expect(tiros.map(\.rep) == [1, 2, 3, 4, 5])
        #expect(tiros.map(\.reps) == [5, 5, 5, 5, 5])
        #expect(tiros.map(\.block) == [1, 1, 1, 1, 1])
        #expect(plan.steps[2].row == [3, 0, 150, 0, 0, 1, 0, 0, 0, 0, 0])
        #expect(plan.steps[0].block == 0)
    }

    @Test func stridesAreASeriesBlock() throws {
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
        #expect(stridesSteps.allSatisfy { $0.block == 1 })
        #expect(stridesSteps.filter { $0.kind == .stride }.map(\.rep) == [1, 2, 3, 4])
        #expect(tiros.blocks.map(\.name) == ["Aquec. 3 km", "4 × 100 m", "2 × 1,5 km"])
        #expect(tiros.blocks.map(\.kind) == [.warmup, .series, .series])
        #expect(tiros.blocks.map(\.meters) == [3_000, 800, 3_000])
        #expect(tiros.total == 6_800)
        #expect(easy.blocks.map(\.name) == ["Aquec. 3 km", "4 × 100 m", "Treino 5 km"])
        #expect(easy.steps.last?.block == 2)
    }

    @Test func limits() {
        let many = PlannedStep(kind: .other, repeats: 41, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .rest, seconds: 60),
        ])
        let fortyTiros = PlannedStep(kind: .other, repeats: 40, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .rest, seconds: 60),
        ])

        #expect(WatchRun.plan(input([many], intervals: true)) == nil)
        #expect(WatchRun.plan(input([fortyTiros], intervals: true))?.blocks.map(\.name) == ["40 × 200 m"])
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
        #expect(plan.blocks == [WatchRunBlock(kind: .steady, meters: 2_000, slow: 310, fast: 290, reps: 0, name: "Treino 2 km")])
        #expect(plan.total == 2_000)
    }

    @Test func stepsCarryNoHeatCorrection() throws {
        let steps = [warmup(), PlannedStep(kind: .active, meters: 8_000, target: .pace(fastest: 295, slowest: 305))]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false)))

        #expect(plan.steps.allSatisfy { $0.row[9] == 0 })
        #expect(plan.steps[1].row == [1, 8_000, 0, 305, 295, 1, 0, 0, 0, 0, 0])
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

    @Test func blocosDoTreinoDeTiros() throws {
        let series = PlannedStep(kind: .other, repeats: 5, children: [
            PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 240, slowest: 246)),
            PlannedStep(kind: .recovery, meters: 400),
        ])
        let steps = [warmup(), series, PlannedStep(kind: .cooldown, meters: 2_000)]

        let plan = try #require(WatchRun.plan(input(steps, intervals: true)))

        #expect(plan.blocks.map(\.name) == ["Aquec. 3 km", "5 × 1 km", "Desaq. 2 km"])
        #expect(plan.blocks.map(\.kind) == [.warmup, .series, .cooldown])
        #expect(plan.blocks.map(\.meters) == [3_000, 7_000, 2_000])
        #expect(plan.steps.map(\.block) == [0] + Array(repeating: 1, count: 10) + [2])
    }

    @Test func descansoParadoFicaNaSerie() throws {
        let series = PlannedStep(kind: .other, repeats: 4, children: [
            PlannedStep(kind: .active, meters: 400, target: .pace(fastest: 230, slowest: 236)),
            PlannedStep(kind: .rest, seconds: 90),
        ])

        let plan = try #require(WatchRun.plan(input([series], intervals: true)))

        #expect(plan.blocks == [WatchRunBlock(kind: .series, meters: 1_600, slow: 236, fast: 230, reps: 4, name: "4 × 400 m")])
        #expect(plan.steps.map(\.block) == Array(repeating: 0, count: 8))
        #expect(plan.steps[1].seconds == 90)
    }

    @Test func descansoForaDaSerieViraPausa() throws {
        let block = PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 250, slowest: 256))
        let steps = [block, PlannedStep(kind: .rest, seconds: 120), block, PlannedStep(kind: .rest, seconds: 90), block]

        let plan = try #require(WatchRun.plan(input(steps, intervals: false)))

        #expect(plan.blocks.map(\.name) == ["Treino 3 km", "Pausa 2 min", "Treino 3 km", "Pausa 90 s", "Treino 3 km"])
        #expect(plan.blocks.map(\.kind) == [.steady, .jog, .steady, .jog, .steady])
        #expect(plan.steps.map(\.block) == [0, 1, 2, 3, 4])
    }

    @Test func duasSeriesIguaisViramDoisBlocos() throws {
        let series = PlannedStep(kind: .other, repeats: 4, children: [
            PlannedStep(kind: .active, meters: 400, target: .pace(fastest: 230, slowest: 236)),
            PlannedStep(kind: .recovery, meters: 200),
        ])
        let steps = [series, PlannedStep(kind: .recovery, meters: 1_000), series]

        let plan = try #require(WatchRun.plan(input(steps, intervals: true)))

        #expect(plan.blocks.map(\.kind) == [.series, .jog, .series])
        #expect(plan.blocks.map(\.name) == ["4 × 400 m", "Trote 1 km", "4 × 400 m"])
        #expect(plan.steps.map(\.block) == Array(repeating: 0, count: 8) + [1] + Array(repeating: 2, count: 8))
    }

    @Test func longaoComPercursoAgrupaPorFaixa() throws {
        let workout = TrainerWorkout(
            day: day, kind: .threshold, title: "Ritmo 18 km", totalMeters: 18_000,
            steps: [
                TrainerStep(kind: .steady, meters: 6_000, zone: 2),
                TrainerStep(kind: .work, meters: 8_000, method: .racePace),
                TrainerStep(kind: .steady, meters: 4_000, zone: 2),
            ],
            rationale: ""
        )
        let steps = [
            PlannedStep(kind: .active, meters: 6_000, target: .pace(fastest: 330, slowest: 345)),
            PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 290, slowest: 300)),
            PlannedStep(kind: .active, meters: 2_000, target: .pace(fastest: 300, slowest: 310)),
            PlannedStep(kind: .active, meters: 3_000, target: .pace(fastest: 285, slowest: 295)),
            PlannedStep(kind: .active, meters: 4_000, target: .pace(fastest: 330, slowest: 345)),
        ]
        let course = CourseAdjustment(targets: [
            target(6_000, 3_000, .flat, shift: 0), target(9_000, 2_000, .climb, shift: 10), target(11_000, 3_000, .descent, shift: -5),
        ])

        let plan = try #require(WatchRun.plan(input(steps, intervals: false, course: course, workout: workout)))

        #expect(plan.label == "RITMO")
        #expect(plan.blocks.map(\.name) == ["Z2 6 km", "Ritmo 8 km", "Z2 4 km"])
        #expect(plan.blocks.map(\.kind) == [.steady, .steady, .steady])
        #expect(plan.blocks.map(\.meters) == [6_000, 8_000, 4_000])
        #expect(plan.blocks[1].slow == 300 && plan.blocks[1].fast == 290)
        #expect(plan.steps.map(\.block) == [0, 1, 1, 1, 2])
    }

    @Test func nomeCortadoEm12() throws {
        let plan = try #require(WatchRun.plan(input([PlannedStep(kind: .cooldown, meters: 12_500)], intervals: false)))

        let name = try #require(plan.blocks.first?.name)
        #expect(name.count <= 12)
        #expect(!name.hasSuffix(" "))
        #expect(name == "Desaq. 12,5")
    }

    @Test func maisDe20BlocosDevolveNil() {
        func alternating(_ count: Int) -> [PlannedStep] {
            (0..<count).map { index in
                PlannedStep(kind: .active, meters: 1_000, target: index.isMultiple(of: 2) ? .pace(fastest: 300, slowest: 310) : .pace(fastest: 280, slowest: 290))
            }
        }

        #expect(WatchRun.plan(input(alternating(21), intervals: false)) == nil)
        #expect(WatchRun.plan(input(alternating(20), intervals: false))?.blocks.count == 20)
    }

    @Test func rowTemOnzePosicoes() throws {
        let plan = try #require(WatchRun.plan(input([warmup(), PlannedStep(kind: .active, meters: 5_000)], intervals: false)))

        #expect(plan.version == 2)
        #expect(plan.steps.allSatisfy { $0.row.count == 11 && $0.row[9] == 0 })
        let row = try #require(plan.blocks.first?.row)
        #expect(row.count == 6)
        #expect(row[0] as? Int == 0)
        #expect(row[1] as? Int == 3_000)
        #expect(row[4] as? Int == 0)
        #expect(row[5] as? String == "Aquec. 3 km")
    }

    @Test func distanceText() {
        #expect(WatchRun.distanceText(400) == "400 m")
        #expect(WatchRun.distanceText(999) == "999 m")
        #expect(WatchRun.distanceText(1_000) == "1 km")
        #expect(WatchRun.distanceText(1_500) == "1,5 km")
        #expect(WatchRun.distanceText(10_000) == "10 km")
        #expect(WatchRun.distanceText(12_500) == "12,5 km")
    }

    @Test func blockNameUsesZoneOrLabel() throws {
        let workout = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 8 km", totalMeters: 8_000,
            steps: [TrainerStep(kind: .warmup, meters: 3_000), TrainerStep(kind: .steady, meters: 5_000, zone: 1)], rationale: ""
        )
        let steps = [warmup(), PlannedStep(kind: .active, meters: 5_000)]
        let vo2 = TrainerWorkout(
            day: day, kind: .vo2max, title: "VO2", totalMeters: 5_000,
            steps: [TrainerStep(kind: .work, meters: 5_000, zone: 5)], rationale: ""
        )

        #expect(WatchRun.plan(input(steps, intervals: false, workout: workout))?.blocks.map(\.name) == ["Aquec. 3 km", "Z1 5 km"])
        #expect(WatchRun.plan(input([PlannedStep(kind: .active, meters: 5_000)], intervals: false, workout: vo2))?.blocks.map(\.name) == ["VO2 5 km"])
        #expect(WatchRun.plan(input([PlannedStep(kind: .active)], intervals: false))?.blocks.map(\.name) == ["Treino"])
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
