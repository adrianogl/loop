import FITReader
import Foundation
import Insights
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct WorkoutGoalCheckTests {
    private let speed = 1_000 / 285.0

    private func steady(from start: Double, meters: Double, startMeters: Double) -> [FITSample] {
        (1...Int(meters / speed)).map { FITSample(t: start + Double($0), distance: startMeters + Double($0) * speed) }
    }

    private func withStop(at stopMeters: Double, seconds: Int, total: Double) -> [FITSample] {
        let first = steady(from: 0, meters: stopMeters, startMeters: 0)
        let stopAt = first.last!.t
        let stopped = (1...seconds).map { FITSample(t: stopAt + Double($0), distance: stopMeters) }
        return [FITSample(t: 0, distance: 0)] + first + stopped + steady(from: stopAt + Double(seconds), meters: total - stopMeters, startMeters: stopMeters)
    }

    private func run(_ id: Int64, day: String, meters: Double, seconds: Double, name: String = "Corrida", samples: [FITSample]? = nil) -> ActivityRecord {
        ActivityRecord(
            activityId: id, typeKey: "running", name: name, start: ISO8601DateFormatter().date(from: "\(day)T10:00:00Z")!, distance: meters, duration: seconds,
            samplesData: samples.map { try! JSONEncoder().encode($0) }, localDay: day
        )
    }

    private func block(_ kind: BlockKind, meters: Double, seconds: Double) -> WorkoutBlock {
        let lap = LapSummary(stepIndex: 0, intensity: nil, startOffset: 0, timerSeconds: seconds, distance: meters, avgSpeed: meters / seconds, avgHeartRate: nil, maxHeartRate: nil)
        return WorkoutBlock(kind: kind, ordinal: 0, label: "", prescribed: nil, laps: [lap], seconds: seconds, distance: meters, avgSpeed: meters / seconds, avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: .noTarget)
    }

    @Test func longRunWithAStopShowsWhereAndComparesWithThePreviousOne() {
        let goal = GoalRecord(kind: .continuousLong, distanceKm: 16, paceSecondsPerKm: 290)
        let previous = run(1, day: "2026-11-01", meters: 16_100, seconds: 4_600, samples: withStop(at: 10_600, seconds: 30, total: 16_100))
        let current = run(2, day: "2026-11-08", meters: 16_000, seconds: 4_600, samples: withStop(at: 11_800, seconds: 38, total: 16_000))

        let entries = WorkoutGoalCheck.entries(record: current, runs: [current, previous], blocks: [], goals: [goal])

        let entry = try! #require(entries.first)
        #expect(entry.status == "1 pausa")
        #expect(!entry.good)
        #expect(entry.lines.contains("Pausa de 38 s no km 11,8."))
        #expect(entry.lines.contains("Maior trecho sem parar: 11,8 km (no longão anterior: 10,6 km)."))
    }

    @Test func longRunWithoutStopsMeetsTheGoal() {
        let goal = GoalRecord(kind: .continuousLong, distanceKm: 16, paceSecondsPerKm: 290)
        let current = run(3, day: "2026-11-12", meters: 16_200, seconds: 4_620, samples: [FITSample(t: 0, distance: 0)] + steady(from: 0, meters: 16_200, startMeters: 0))

        let entry = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: [], goals: [goal]).first

        #expect(entry?.status == "cumprida")
        #expect(entry?.good == true)
    }

    @Test func intervalsCompareActiveBlocksWithTheGoalPace() {
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let current = run(4, day: "2026-11-10", meters: 9_800, seconds: 3_300, name: "Tiros 6x1000")
        let blocks = [block(.warmup, meters: 2_500, seconds: 840), block(.active, meters: 1_000, seconds: 238), block(.recovery, meters: 300, seconds: 120), block(.active, meters: 1_000, seconds: 238)]

        let entry = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: blocks, goals: [goal]).first

        #expect(entry?.lines.first == "Blocos fortes a 3:58/km, 2 s/km mais rápido que o pace da meta (4:00/km).")
        #expect(entry?.lines.last == "Para bater a meta, o ritmo é de 4:00/km do começo ao fim dos 10 km.")
        #expect(entry?.good == true)
    }

    @Test func goalUsesTheSamePaceAsTheBlocksOnTheScreen() throws {
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let current = run(9, day: "2026-11-10", meters: 9_800, seconds: 3_300, name: "Tiros 6x1000")
        let blocks = [block(.active, meters: 100, seconds: 19), block(.active, meters: 100, seconds: 19), block(.active, meters: 1_000, seconds: 230)]

        let entry = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: blocks, goals: [goal]).first

        #expect(entry?.lines.first == "Blocos fortes a 3:50/km, 10 s/km mais rápido que o pace da meta (4:00/km).")
        #expect(entry?.summary == "tiros a 3:50, 10 s/km mais rápidos que o ritmo da meta")
        #expect(workPace(blocks: blocks)?.pace.rounded() == 230)
    }

    @Test func raceAtTheGoalDistanceComparesTheTime() {
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let current = run(5, day: "2026-11-11", meters: 10_050, seconds: 2_450)

        let races = RaceIndex(pending: [Day(iso: "2026-11-11")!: [RaceTarget(distance: 10_000)]])

        let entry = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: [], goals: [goal], races: races).first

        #expect(WorkoutGoalCheck.entries(record: current, runs: [current], blocks: [], goals: [goal]).isEmpty)
        #expect(entry?.status == "ainda não")
        #expect(entry?.lines.first?.hasPrefix("10 km em 40:38") == true)
    }

    @Test func anyRunThatBeatsTheTimeSaysSo() {
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_700)
        let fast = run(10, day: "2026-11-15", meters: 10_000, seconds: 2_670, name: "Rodagem")
        let slow = run(11, day: "2026-11-16", meters: 10_000, seconds: 3_000, name: "Rodagem")
        let short = run(12, day: "2026-11-17", meters: 9_800, seconds: 2_500, name: "Rodagem")

        let entry = WorkoutGoalCheck.entries(record: fast, runs: [fast], blocks: [block(.active, meters: 10_000, seconds: 2_670)], goals: [goal]).first

        #expect(entry?.status == "cumprida")
        #expect(entry?.good == true)
        #expect(entry?.lines == ["10 km em 44:30: meta batida."])
        #expect(WorkoutGoalCheck.entries(record: slow, runs: [slow], blocks: [block(.active, meters: 10_000, seconds: 3_000)], goals: [goal]).isEmpty)
        #expect(WorkoutGoalCheck.entries(record: short, runs: [short], blocks: [block(.active, meters: 9_800, seconds: 2_500)], goals: [goal]).isEmpty)
    }

    @Test func easyRunNearTheLongDistanceShowsNoGoal() {
        let goals = [GoalRecord(kind: .continuousLong, distanceKm: 16, paceSecondsPerKm: 290), GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)]
        let current = run(6, day: "2026-11-13", meters: 12_660, seconds: 3_700, name: "Rodagem", samples: [FITSample(t: 0, distance: 0)] + steady(from: 0, meters: 12_660, startMeters: 0))
        let blocks = [block(.active, meters: 12_660, seconds: 3_700)]

        #expect(WorkoutGoalCheck.entries(record: current, runs: [current], blocks: blocks, goals: goals).isEmpty)
    }

    @Test func longRunShowsOnlyTheLongGoal() {
        let long = GoalRecord(kind: .continuousLong, distanceKm: 16, paceSecondsPerKm: 290)
        let time = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let current = run(7, day: "2026-11-14", meters: 16_200, seconds: 4_620, name: "Longão", samples: [FITSample(t: 0, distance: 0)] + steady(from: 0, meters: 16_200, startMeters: 0))
        let blocks = [block(.active, meters: 16_200, seconds: 4_620)]

        let entries = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: blocks, goals: [long, time])

        #expect(entries.map(\.id) == [long.id.uuidString])
    }

    @Test func intervalsShowOnlyTheTimeGoal() {
        let long = GoalRecord(kind: .continuousLong, distanceKm: 16, paceSecondsPerKm: 290)
        let time = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let current = run(8, day: "2026-11-10", meters: 9_800, seconds: 3_300, name: "Tiros 6x1000")
        let blocks = [block(.active, meters: 1_000, seconds: 238), block(.active, meters: 1_000, seconds: 238)]

        let entries = WorkoutGoalCheck.entries(record: current, runs: [current], blocks: blocks, goals: [long, time])

        #expect(entries.map(\.id) == [time.id.uuidString])
    }
}
