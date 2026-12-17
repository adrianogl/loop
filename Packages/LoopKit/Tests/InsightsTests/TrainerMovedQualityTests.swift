import FITReader
import Foundation
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerMovedQualityTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var raceDay: Day { monday.adding(days: 12 * 7 + 5) }

    private func baseHistory(extra: [TrainerRun] = []) -> TrainerHistory {
        var runs: [TrainerRun] = []
        for week in 1...4 {
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            runs.append(TrainerRun(activityId: base + 1, day: start, meters: 8_000, seconds: 8 * 340, kind: .easy))
            runs.append(TrainerRun(
                activityId: base + 2, day: start.adding(days: 1), meters: 10_000, seconds: 10 * 262, kind: .tempo,
                activeOnTarget: 3, activeTotal: 3
            ))
            runs.append(TrainerRun(activityId: base + 3, day: start.adding(days: 2), meters: 8_000, seconds: 8 * 340, kind: .easy))
            runs.append(TrainerRun(activityId: base + 4, day: start.adding(days: 5), meters: Double(18 - week) * 1_000, seconds: Double(18 - week) * 335, kind: .long))
        }
        return TrainerHistory(runs: runs + extra, readiness: [:], predictions: [10_000: 2_580, 5_000: 1_230])
    }

    private func plan() -> TrainerPlan {
        let target = TrainerTarget(kind: .race, name: "Meia", date: raceDay, distanceMeters: 21_097.5, goalSeconds: 5_700)
        return TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [], history: baseHistory(), today: monday, now: now,
            startMeters: 70_000
        )
    }

    private func lap(_ step: Int, _ intensity: StepIntensity, meters: Double, seconds: Double) -> LapSummary {
        LapSummary(stepIndex: step, intensity: intensity, startOffset: 0, timerSeconds: seconds, distance: meters, avgSpeed: meters / seconds)
    }

    private func easyWithStrides() -> ActivityRecord {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 10_000), target: .speed(low: 3.2, high: 3.5)),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 100), target: .speed(low: 4.4, high: 4.8)),
            PrescribedStep(index: 2, intensity: .rest, duration: .time(seconds: 60), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 6), target: .open),
        ]
        var laps = (0..<10).map { _ in lap(0, .active, meters: 1_000, seconds: 295) }
        for _ in 0..<6 {
            laps.append(lap(1, .active, meters: 100, seconds: 22))
            laps.append(lap(2, .rest, meters: 40, seconds: 60))
        }
        return record(1, name: "Rodagem 10,6 km", meters: 10_840, seconds: 3_400, steps: steps, laps: laps)
    }

    private func vo2Run() -> ActivityRecord {
        let steps = [
            PrescribedStep(index: 0, intensity: .warmup, duration: .distance(meters: 3_000), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 1_000), target: .speed(low: 4.2, high: 4.4)),
            PrescribedStep(index: 2, intensity: .rest, duration: .time(seconds: 150), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 5), target: .open),
        ]
        var laps = [lap(0, .warmup, meters: 3_000, seconds: 990)]
        for _ in 0..<5 {
            laps.append(lap(1, .active, meters: 1_000, seconds: 232))
            laps.append(lap(2, .rest, meters: 50, seconds: 150))
        }
        return record(2, name: "VO2 8,3 km", meters: 8_250, seconds: 2_900, steps: steps, laps: laps)
    }

    private func record(_ id: Int64, name: String, meters: Double, seconds: Double, steps: [PrescribedStep], laps: [LapSummary]) -> ActivityRecord {
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
        return ActivityRecord(
            activityId: id, typeKey: "running", name: "Corrida", start: .now, distance: meters, duration: seconds,
            workoutName: name, structureData: try? JSONEncoder().encode(structure)
        )
    }

    private func trainerRun(_ record: ActivityRecord, day: Day, kind: RunKind? = nil) throws -> TrainerRun {
        let data = try #require(record.structureData)
        let structure = try JSONDecoder().decode(WorkoutStructure.self, from: data)
        let target = blockTarget(buildBlocks(structure, zones: nil))
        return TrainerRun(
            activityId: record.activityId, day: day, meters: record.distance ?? 0, seconds: record.duration ?? 0,
            kind: kind ?? classifyRun(record, longGoalKm: nil, raceGoalKms: []),
            activeOnTarget: target?.onTarget, activeTotal: target?.total, activeOnTargetMeters: target?.onTargetMeters,
            activeMeters: target?.meters, workPaceSeconds: workPace(record)?.pace, blocksPaceSeconds: blockWork(record)?.paceSeconds
        )
    }

    private func week(_ plan: TrainerPlan) throws -> (threshold: TrainerWorkout, vo2: TrainerWorkout, host: Day) {
        let start = plan.weeks[0].start
        let days = plan.workouts.filter { $0.day >= start && $0.day < start.adding(days: 7) }
        let threshold = try #require(days.first { $0.kind == .threshold })
        let vo2 = try #require(days.first { $0.kind == .vo2max })
        let host = try #require(days.first { $0.kind == .easy && $0.day < vo2.day && $0.day != threshold.day })
        return (threshold, vo2, host.day)
    }

    private func thresholdRun(_ day: Day) -> TrainerRun {
        TrainerRun(activityId: 3, day: day, meters: 10_000, seconds: 2_620, kind: .tempo, activeOnTarget: 3, activeTotal: 3)
    }

    @Test func easyRunWithStridesIsClassifiedAsEasy() {
        #expect(classifyRun(easyWithStrides(), longGoalKm: nil, raceGoalKms: []) == .easy)
        #expect(blockWork(easyWithStrides()) == nil)
    }

    @Test func easyRunWithStridesDoesNotCountAsTheVo2() throws {
        let plan = plan()
        let (threshold, vo2, host) = try week(plan)
        let history = baseHistory(extra: [try trainerRun(easyWithStrides(), day: host), thresholdRun(threshold.day)])

        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day) == nil)
        let outcome = TrainerEngine.status(of: vo2, history: history, today: vo2.day, plan: plan)
        #expect(outcome.status == .today)
        #expect(outcome.run == nil)
        #expect(TrainerEngine.hostedWorkout(on: host, plan: plan, history: history, today: vo2.day) == nil)
    }

    @Test func structuredEasyRunTaggedAsIntervalsStillDoesNotCountAsTheVo2() throws {
        let plan = plan()
        let (threshold, vo2, host) = try week(plan)
        let tagged = try trainerRun(easyWithStrides(), day: host, kind: .intervals)
        let history = baseHistory(extra: [tagged, thresholdRun(threshold.day)])

        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day) == nil)
    }

    @Test func realVo2DoneOnAnEasyDayStillCounts() throws {
        let plan = plan()
        let (threshold, vo2, host) = try week(plan)
        let run = try trainerRun(vo2Run(), day: host)
        let history = baseHistory(extra: [run, thresholdRun(threshold.day)])

        #expect(run.kind == .intervals)
        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day)?.activityId == 2)
        #expect(TrainerEngine.hostedWorkout(on: host, plan: plan, history: history, today: vo2.day)?.day == vo2.day)
    }

    private func pacedVo2(_ plan: TrainerPlan, day: Day) -> TrainerPlan {
        var paced = plan
        guard let index = paced.workouts.firstIndex(where: { $0.day == day }) else { return paced }
        paced.workouts[index].steps = [
            TrainerStep(kind: .warmup, meters: 3_000),
            TrainerStep(kind: .work, repeats: 5, meters: 1_000, paceLow: 230, paceHigh: 236, method: .intervals),
            TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 150),
        ]
        return paced
    }

    @Test func pacedVo2AcceptsIntervalsNearItsPace() throws {
        let (threshold, vo2, host) = try week(plan())
        let plan = pacedVo2(plan(), day: vo2.day)
        let history = baseHistory(extra: [try trainerRun(vo2Run(), day: host), thresholdRun(threshold.day)])

        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day)?.activityId == 2)
    }

    @Test func slowIntervalsDoNotCountAsTheVo2() throws {
        let (threshold, vo2, host) = try week(plan())
        let plan = pacedVo2(plan(), day: vo2.day)
        var run = try trainerRun(vo2Run(), day: host)
        run.blocksPaceSeconds = 330
        let history = baseHistory(extra: [run, thresholdRun(threshold.day)])

        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day) == nil)
    }

    @Test func shortIntervalsDoNotCountAsALongerVo2() throws {
        let (threshold, vo2, host) = try week(plan())
        let plan = pacedVo2(plan(), day: vo2.day)
        var run = try trainerRun(vo2Run(), day: host)
        run.activeMeters = 2_000
        let history = baseHistory(extra: [run, thresholdRun(threshold.day)])

        #expect(TrainerEngine.matchedRun(for: vo2, plan: plan, history: history, today: vo2.day) == nil)
    }
}
