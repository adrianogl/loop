import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerWorkoutContentTests {
    private let paces = TrainerPaces(easy: 340, long: 335, threshold: 245, vo2max: 228, race: 255)

    private func paces(threshold: Double, race: Double? = nil) -> TrainerPaces {
        TrainerPaces(
            easy: threshold * 1.3, long: threshold * 1.28, threshold: threshold, vo2max: TrainerEngine.vo2Pace(threshold: threshold), race: race
        )
    }

    private func week(
        _ index: Int, km: Double = 80, phase: TrainerPhase = .base, isRecovery: Bool = false, cycle: TrainerWeekCycle? = nil
    ) -> TrainerWeek {
        var week = TrainerWeek(
            index: index, start: monday.adding(days: (index - 1) * 7), phase: phase, isRecovery: isRecovery, plannedMeters: km * 1_000,
            longMeters: 20_000, thresholdFocus: "", vo2Focus: ""
        )
        week.cycle = cycle
        return week
    }

    private func blocks(_ session: TrainerQualitySession) -> [String] {
        session.blocks.map { "\($0.repeats)x\(Int($0.meters))" }
    }

    private func total(_ session: TrainerQualitySession) -> Double {
        session.blocks.reduce(0) { $0 + Double($1.repeats) * $1.meters }
    }

    private func create(_ target: TrainerTarget, start: Double = 60_000, peak: Double = 80_000, history: TrainerHistory? = nil) -> TrainerPlan {
        TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [], history: history ?? makeHistory(), today: monday, now: now,
            startMeters: start, peakMeters: peak
        )
    }

    @Test(arguments: [5_000.0, 10_000, 21_097.5, 42_195])
    func raceWithoutAGoalUsesTheEquivalentPace(meters: Double) {
        let target = TrainerTarget(kind: .race, name: "Prova", date: monday.adding(days: 40), distanceMeters: meters)
        let runner = paces(threshold: 240)
        let workout = TrainerEngine.raceWorkout(day: monday, target: target, paces: runner)
        let pace = TrainerEngine.equivalentPace(threshold: 240, meters: meters)

        #expect(abs(((workout.paceLow ?? 0) + (workout.paceHigh ?? 0)) / 2 - pace) <= 1)
        #expect(workout.rationale.contains("Sem meta, o ritmo é \(TrainerEngineText.pace(pace))/km"))
    }

    @Test func raceWithoutDistanceUsesTheThreshold() {
        let target = TrainerTarget(kind: .race, name: "Prova", date: monday.adding(days: 40))
        let workout = TrainerEngine.raceWorkout(day: monday, target: target, paces: paces(threshold: 240))

        #expect(((workout.paceLow ?? 0) + (workout.paceHigh ?? 0)) / 2 == 240)
    }

    @Test func racePaceWithoutAGoalEndsOnTheEquivalentPace() {
        let target = TrainerTarget(kind: .race, name: "Prova", date: monday.adding(days: 80), distanceMeters: 21_097.5)
        let weeks = (1...6).map { week($0, phase: .specific) }
        let pace = TrainerEngine.targetPace(paces: paces(threshold: 240), target: target, week: weeks[5], weeks: weeks)

        #expect(abs(pace - TrainerEngine.equivalentPace(threshold: 240, meters: 21_097.5)) < 1)
        #expect(pace > 240)
    }

    @Test(arguments: [
        (5_000.0, ["2x2000", "1x3000", "1x3000"]), (10_000.0, ["4x2000", "3x3000", "2x5000", "1x8000", "1x8000"]),
    ] as [(Double, [String])])
    func goalPaceLadderFitsTheDistance(distance: Double, expected: [String]) {
        let ladder = expected.indices.map { TrainerEngine.goalPaceBlock(step: $0, distance: distance) }

        #expect(ladder.map { "\($0.repeats)x\(Int($0.meters))" } == expected)
    }

    @Test func goalPaceLadderNeverShrinksTheLongestBlock() {
        for distance in [1_500.0, 3_000, 5_000, 8_000, 10_000, 12_000, 15_000, 21_097.5, 30_000, 42_195] {
            for km in stride(from: 15.0, through: 110, by: 5) {
                var longest = 0.0
                for step in 0..<12 {
                    let session = TrainerEngine.goalPaceSession(step: step, week: week(1, km: km), distance: distance)
                    let block = session.blocks[0]
                    let label = "\(distance) \(km) \(step) \(blocks(session))"
                    #expect(total(session) <= min(distance, 15_000, km * 200) + 1, "\(label)")
                    #expect(block.repeats > 1 || block.meters < distance, "\(label)")
                    #expect(block.meters >= longest, "\(label)")
                    longest = block.meters
                }
            }
        }
    }

    @Test func goalPaceTextSaysWhyThePaceIsNotTheGoal() {
        func text(_ pace: Double, goal: Double, threshold: Double, grows: Bool = true) -> String {
            TrainerEngineText.goalPaceRationale(
                title: "Pace-alvo", session: TrainerEngine.goalPaceSession(step: 0, week: week(1), distance: 10_000), restSeconds: 90,
                note: TrainerGoalPaceNote(pace: pace, goal: goal, threshold: threshold, previousClosed: true, grows: grows, shortfall: nil)
            )
        }

        #expect(text(240, goal: 235, threshold: 240).contains("ainda não o da meta (3:55/km), porque o pace-alvo nunca fica mais rápido que o seu limiar."))
        #expect(text(250, goal: 245, threshold: 240).contains("se aproxima da meta na fase específica."))
        #expect(text(245, goal: 250, threshold: 240).contains("mais rápido que o da meta (4:10/km)"))
        #expect(!text(245, goal: 245, threshold: 240).contains("da meta"))
        #expect(!text(245, goal: 245, threshold: 240, grows: false).contains("o bloco cresce"))
    }

    @Test func goalPaceReasonNeverPromisesTheGoalPace() throws {
        let target = TrainerTarget(
            kind: .paceDistance, name: "Meta", date: monday.adding(days: 13 * 7 + 5), distanceMeters: 10_000, goalPace: 255
        )
        let plan = create(target)
        let workout = try #require(plan.workouts.first { $0.method == .goalPace })
        let reason = try #require(TrainerEngine.reason(for: workout))

        #expect(!workout.title.contains("meta") && !workout.rationale.contains("no pace da meta"))
        #expect(!reason.format.contains("no pace da meta") && !reason.purpose.contains("no pace da"))
    }

    @Test func loweredHillsKeepSixRepeats() throws {
        let weeks = (1...12).map { week($0) }
        let hills = try #require(weeks.first { TrainerEngine.vo2Format(week: $0, weeks: weeks) == .hills })
        let full = TrainerEngine.vo2Session(week: hills, weeks: weeks, lowered: false)
        let lowered = TrainerEngine.vo2Session(week: hills, weeks: weeks, lowered: true)

        #expect(full.variant == .hills && lowered.variant == .hills)
        #expect(lowered.blocks.map(\.repeats) == [TrainerEngineConstants.hillRecoveryRepeats])
        #expect(TrainerEngineConstants.hillRecoveryRepeats == 6)
    }

    @Test(arguments: [
        (72.0, 0, false, ["4x2000"]), (72, 1, false, ["2x4000"]), (85, 1, false, ["2x4000"]), (47, 0, false, ["2x2000"]), (80, 0, false, ["4x2000"]), (80, 1, false, ["2x4000"]), (47, 1, false, ["1x4000"]), (60, 1, false, ["2x3000"]),
        (30, 0, false, ["2x2000"]), (80, 0, true, ["3x2000"]),
    ] as [(Double, Int, Bool, [String])])
    func cycleThresholdStaysNearTenPercentOfTheWeek(km: Double, slot: Int, lowered: Bool, expected: [String]) {
        let cycle = TrainerWeekCycle(focus: .performance, weeks: 12, referenceMeters: 10_000)
        let session = TrainerEngine.cycleThreshold(week(slot + 1, km: km, cycle: cycle), slot: slot, lowered: lowered)

        #expect(blocks(session) == expected)
        #expect(total(session) <= max(km * 100, 4_000) + 1_000)
    }

    @Test func vo2EmphasisStillReducesTheThreshold() {
        let session = TrainerQualitySession(
            kind: .threshold, method: .cruiseIntervals, blocks: [TrainerQualityBlock(repeats: 2, meters: 3_000)], closing: false
        )

        #expect(blocks(TrainerEngine.smallerThreshold(session)) == ["2x2000"])
        #expect(blocks(TrainerEngine.smallerThreshold(TrainerEngine.smallerThreshold(session))) == ["2x2000"])
    }

    @Test func thresholdReasonListsThePaceOfEachBlock() throws {
        let plan = makePlan()
        let progressive = try #require(plan.workouts.first { $0.variant == .progressiveThreshold })
        let reason = try #require(TrainerEngine.reason(for: progressive))
        let centers = progressive.steps.filter(\.isMainWork).map { (($0.paceLow ?? 0) + ($0.paceHigh ?? 0)) / 2 }

        #expect(Set(centers).count == 3)
        #expect(reason.pace.contains("Na ordem, os blocos saem a \(centers.dropLast().map(TrainerEngineText.pace).joined(separator: ", ")) e"))
    }

    @Test func stridesHaveTheirOwnMethodAndStandingRest() throws {
        let plan = makePlan()
        let strides = try #require(plan.workouts.first { $0.variant == .strides })
        let series = strides.steps.filter { $0.kind != .steady }

        #expect(series.count == 2 && series.allSatisfy { $0.method == .strides })
        #expect(!strides.steps.contains { $0.kind == .work && $0.isMainWork })
        #expect(strides.rationale.contains("1:00 parado entre elas") && !strides.rationale.contains("andando"))
    }

    @Test func oldStridesDoNotCountAsAChange() throws {
        let plan = makePlan()
        let index = try #require(plan.workouts.firstIndex { $0.variant == .strides })
        var old = plan
        for step in old.workouts[index].steps.indices where old.workouts[index].steps[step].kind != .steady {
            old.workouts[index].steps[step].method = .repetition
        }

        #expect(TrainerEngine.sameContent(old.workouts[index], plan.workouts[index]))
    }

    @Test(arguments: [200.0, 245, 280, 330, 400])
    func vo2RepsStayWithinFiveMinutes(threshold: Double) {
        let runner = paces(threshold: threshold)
        for block in [1_500.0, 1_200, 1_000, 800, 400] {
            let session = TrainerQualitySession(
                kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: 4, meters: block)], closing: true
            )
            let timed = TrainerEngine.timedVo2(session, paces: runner)
            for item in timed.blocks { #expect(item.meters / 1_000 * runner.vo2max <= 300, "\(threshold) \(block)") }
            #expect(abs(total(timed) - total(session)) <= timed.blocks[0].meters / 2)
        }
    }

    @Test func slowVo2TextExplainsTheShorterRep() throws {
        var history = makeHistory()
        history.predictions = [10_000: 3_600, 5_000: 1_730]
        let plan = create(halfMarathon, history: history)
        let workout = try #require(plan.workouts.first { $0.rationale.contains("passaria de 5 min") })

        #expect(workout.kind == .vo2max)
        #expect(workout.steps.filter { $0.kind == .work && $0.isMainWork }.allSatisfy { $0.meters / 1_000 * plan.paces.vo2max <= 300 })
    }

    @Test func racePaceStaysWithinTwentyPercentOfTheWeek() {
        let weeks = (1...20).map { week($0, km: 50, phase: .specific) }
        let sessions = weeks.compactMap { TrainerEngine.racePaceSession(week: $0, weeks: weeks, target: halfMarathon) }
        let small = [week(1, km: 15, phase: .specific)]

        #expect(sessions.map(total).max() == 8_000)
        #expect(TrainerEngine.racePaceSession(week: small[0], weeks: small, target: halfMarathon).map(blocks) == ["1x4000"])
    }

    @Test func fartlekFitsTheOptionalLimit() throws {
        let fast = try #require(TrainerEngine.fartlekMinimumMeters(paces: paces(threshold: 230), unit: 1_000))
        #expect(TrainerEngine.fartlekRepeats(fitting: fast) == 6)
        for threshold in stride(from: 200.0, through: 420, by: 10) {
            let runner = paces(threshold: threshold)
            guard let meters = TrainerEngine.fartlekMinimumMeters(paces: runner, unit: 1_000) else { continue }
            let workout = TrainerEngine.fartlekWorkout(day: monday, meters: meters, paces: runner)
            #expect(meters <= TrainerEngine.optionalLimit(paces: runner))
            #expect(abs(workout.steps.reduce(0) { $0 + Double($1.repeats) * $1.meters } - meters) < 1)
            #expect(workout.rationale.contains("\(workout.steps.first { $0.kind == .work }?.repeats ?? 0) × 500 m forte"))
        }
        #expect(TrainerEngine.fartlekMinimumMeters(paces: paces(threshold: 600), unit: 1_000) == nil)
    }

    @Test func progressiveLongNeverPassesTheMarathonPace() throws {
        for goal in [220.0, 240, 262, 300] {
            let target = TrainerTarget(kind: .paceDistance, name: "Meta", date: monday.adding(days: 96), distanceMeters: 21_000, goalPace: goal)
            let plan = create(target)
            for long in plan.workouts where long.kind == .long {
                for step in long.steps.dropFirst() where step.paceLow != nil {
                    #expect(((step.paceLow ?? 0) + (step.paceHigh ?? 0)) / 2 >= plan.paces.marathonPace - 1, "\(goal)")
                }
            }
        }
    }

    @Test func generatedPlansKeepTheWorkoutInvariants() {
        let date = monday.adding(days: 10 * 7 + 5)
        let races = [5_000.0, 10_000, 21_097.5, 42_195].map { TrainerTarget(kind: .race, name: "Prova", date: date, distanceMeters: $0) }
        let goals = [5_000.0, 10_000, 21_097.5].flatMap { meters in
            [230.0, 330].map { TrainerTarget(kind: .paceDistance, name: "Meta", date: date, distanceMeters: meters, goalPace: $0) }
        }
        for target in races + goals {
            for (seconds, start, peak) in [(2_160.0, 60_000.0, 85_000.0), (3_300, 25_000, 40_000), (4_200, 15_000, 25_000)] {
                var history = makeHistory()
                history.predictions = [10_000: seconds, 5_000: seconds * 0.48]
                let plan = create(target, start: start, peak: peak, history: history)
                for workout in plan.workouts where workout.totalMeters > 0 {
                    let label = "\(target.kind) \(target.distanceMeters ?? 0) \(seconds) \(workout.day) \(workout.title)"
                    let sum = workout.steps.reduce(0) { $0 + Double($1.repeats) * $1.meters } + (TrainerEngine.lastDescent(of: workout)?.meters ?? 0)
                    #expect(workout.steps.isEmpty || abs(sum - workout.totalMeters) < 1, "\(label)")
                    #expect((workout.paceLow ?? 0) <= (workout.paceHigh ?? .infinity), "\(label)")
                    #expect(workout.steps.allSatisfy { ($0.paceLow ?? 0) <= ($0.paceHigh ?? .infinity) && $0.repeats > 0 }, "\(label)")
                    let main = workout.steps.filter { $0.kind == .work && $0.isMainWork }
                    if workout.method == .goalPace {
                        let week = plan.weeks.first { $0.start == workout.day.weekStart }?.skeletonMeters ?? 0
                        let meters = main.reduce(0) { $0 + Double($1.repeats) * $1.meters }
                        #expect(meters <= min(target.distanceMeters ?? 0, 15_000, max(week * 0.2, 1_000)) + 1, "\(label)")
                    }
                    if workout.kind == .race, target.goalPace == nil, let meters = target.distanceMeters {
                        let pace = TrainerEngine.equivalentPace(threshold: plan.paces.threshold, meters: meters)
                        #expect(abs(((workout.paceLow ?? 0) + (workout.paceHigh ?? 0)) / 2 - pace) <= 1, "\(label)")
                    }
                }
            }
        }
    }
}
