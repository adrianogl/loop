import FITReader
import Foundation
import Insights
import Storage
import Testing
import TrainingCore
@testable import loop

@Suite struct BlocksAnalysisTests {
    private static let start = Day(iso: "2026-12-07")!
    private static let today = Day(iso: "2026-12-11")!

    private static func thresholdRecord(name: String = "Limiar qua 09/12", paces: [Double] = [247, 248, 244]) -> ActivityRecord {
        let target = StepTarget.speed(low: 1_000 / 250, high: 1_000 / 244)
        var steps = [PrescribedStep(index: 0, intensity: .warmup, duration: .distance(meters: 3_000), target: .open)]
        var laps = [LapSummary(stepIndex: 0, intensity: .warmup, startOffset: 0, timerSeconds: 885, distance: 3_000, avgHeartRate: 140)]
        var offset = 885.0
        for (block, meters) in [3_000.0, 2_000, 1_000].enumerated() {
            let index = steps.count
            steps.append(PrescribedStep(index: index, intensity: .active, duration: .distance(meters: meters), target: target))
            let seconds = meters * paces[block] / 1_000
            laps.append(LapSummary(stepIndex: index, intensity: .active, startOffset: offset, timerSeconds: seconds, distance: meters, avgHeartRate: 168))
            offset += seconds
            guard block < 2 else { continue }
            steps.append(PrescribedStep(index: index + 1, intensity: .rest, duration: .time(seconds: 60), target: .open))
            laps.append(LapSummary(stepIndex: index + 1, intensity: .rest, startOffset: offset, timerSeconds: 60, distance: 110, avgHeartRate: 140))
            offset += 60
        }
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
        return ActivityRecord(
            activityId: 1, typeKey: "running", name: name, start: .now, distance: 9_240, duration: 2_680, averageHR: 155,
            workoutName: name, structureData: try? JSONEncoder().encode(structure)
        )
    }

    @Test func lastRunPaceAndHeartRateComeFromTheBlocks() throws {
        let record = Self.thresholdRecord()
        let pace = try #require(LastRunBuilder.paceSeconds(record))

        #expect(abs(pace - (3 * 247 + 2 * 248 + 244) / 6.0) < 0.01)
        #expect(LastRunBuilder.heartRate(record) == 168)
        #expect(LastRunBuilder.blocksOnTarget(record)?.onTarget == 3)
        #expect(LastRunBuilder.blocksOnTarget(record)?.total == 3)
    }

    @Test func continuousRunKeepsTheWholeRunPace() {
        let record = ActivityRecord(activityId: 2, typeKey: "running", name: "Rodagem", start: .now, distance: 10_000, duration: 3_300, averageHR: 140, workoutName: "Rodagem")

        #expect(LastRunBuilder.paceSeconds(record) == 330)
        #expect(LastRunBuilder.heartRate(record) == 140)
        #expect(LastRunBuilder.blocksOnTarget(record) == nil)
    }

    @Test func similarRunsShareTheSameBase() {
        let current = Self.thresholdRecord()
        let withBlocks = Self.thresholdRecord(name: "Limiar qua 02/12")
        withBlocks.activityId = 3
        withBlocks.start = current.start.addingTimeInterval(-7 * 86_400)
        let withoutBlocks = ActivityRecord(
            activityId: 4, typeKey: "running", name: "Limiar", start: current.start.addingTimeInterval(-3 * 86_400),
            distance: 9_000, duration: 2_700, averageHR: 150, workoutName: "Limiar"
        )

        #expect(LastRunBuilder.sameBase(current, withBlocks))
        #expect(!LastRunBuilder.sameBase(current, withoutBlocks))
    }

    @Test func slowBlockCountsOffTarget() {
        let record = Self.thresholdRecord(paces: [247, 262, 244])

        #expect(LastRunBuilder.blocksOnTarget(record)?.onTarget == 2)
    }

    private static func report(onTarget: Int?) -> WeeklyReport {
        let runs = [ReportRun(title: "Limiar", kilometers: 9.2, score: 80, day: start.adding(days: 2).iso, kind: .threshold, activeOnTarget: onTarget, activeTotal: onTarget == nil ? nil : 3)]
        let sessions = [PlannedSession(day: start.adding(days: 2), title: "Limiar", kilometers: 9, kind: .threshold)]
        return WeeklyReportBuilder.report(start: start, isCurrent: true, runs: runs, plannedKm: nil, race: nil, sessions: sessions, today: today)
    }

    @Test func qualityOnTargetNeedsTheBlocksOnTarget() {
        #expect(Self.report(onTarget: 3).quality == ReportCount(done: 1, planned: 1))
        #expect(Self.report(onTarget: 2).quality == ReportCount(done: 0, planned: 1))
        #expect(Self.report(onTarget: nil).quality == ReportCount(done: 1, planned: 1))
        #expect(Self.report(onTarget: 2).days[2].offTarget)
        #expect(!Self.report(onTarget: 3).days[2].offTarget)
    }

    @Test func trainerDayShowsBlockPace() {
        let run = TrainerRun(
            activityId: 1, day: Self.today, meters: 9_240, seconds: 2_680, kind: .tempo, averageHeartRate: 155,
            blocksPaceSeconds: 247, blocksHeartRate: 168
        )
        let continuous = TrainerRun(activityId: 2, day: Self.today, meters: 10_000, seconds: 3_000, kind: .easy)

        #expect(TrainerText.runPace(run) == "4:07/km")
        #expect(TrainerText.runPace(continuous) == "5:00/km")
    }
}
