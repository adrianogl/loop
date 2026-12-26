import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerCycleFociTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func plan(
        _ focus: TrainerFocus, weeks: Int = 12, reference: Double? = 10_000, emphasis: TrainerEmphasis? = nil, longDay: Int = 6,
        structure: [Int: TrainerDayKind]? = nil, start meters: Double = 72_000, peak: Double? = nil
    ) -> TrainerPlan {
        let runs = focus == .comeback ? 4 : 6
        let off: Set<Int> = focus == .comeback ? [2, 5, 7] : [longDay == 7 ? 1 : 7]
        let days = TrainerDayPreference(runs: runs, optional: false, offDays: off, longDay: longDay)
        let settings = TrainerCycleSettings(
            focus: focus, referenceMeters: focus == .performance ? reference : nil, weeks: weeks, continuous: true, increaseMeters: 5_000,
            maximumPeakMeters: 95_000, emphasis: emphasis
        )
        let suggested = TrainerEngine.cycleSuggestedVolumes(focus: focus, weeks: weeks, normalMeters: meters, comfortableMeters: 95_000, runs: runs)
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: settings), structure: structure ?? TrainerEngine.suggestedStructure(days),
            strength: [], history: TrainerHistory(runs: []), today: start, now: now, startMeters: suggested.start, peakMeters: peak ?? suggested.peak,
            dayPreference: days, paceOverrides: [.easy: 300, .long: 300, .threshold: 250]
        )
    }

    private func workouts(_ plan: TrainerPlan, _ week: TrainerWeek) -> [TrainerWorkout] {
        plan.workouts.filter { $0.day >= week.start && $0.day <= week.start.adding(days: 6) }
    }

    @Test func everyCycleStaysInsideTheLimits() {
        for focus in TrainerFocus.allCases {
            for weeks in TrainerEngine.cycleLengths {
                let plan = plan(focus, weeks: weeks)
                let label = "\(focus) \(weeks)"
                let own = plan.ownWeeks.sorted { $0.index < $1.index }
                #expect(own.count == weeks, "\(label)")
                #expect(own.map(\.targetMeters).max() ?? 0 <= 95_000, "\(label)")
                var hardest = 0.0
                for (offset, week) in own.enumerated() {
                    let name = "\(label) S\(week.index)"
                    #expect(week.isRecovery == ((offset + 1) % 4 == 0), "\(name)")
                    if week.isRecovery {
                        #expect(week.targetMeters < hardest, "\(name)")
                        hardest = 0
                    } else {
                        #expect(week.targetMeters >= hardest, "\(name)")
                        hardest = week.targetMeters
                    }
                    let days = workouts(plan, week)
                    let share = focus == .endurance ? 0.33 : 0.30
                    let long = days.first { $0.kind == .long }?.totalMeters ?? 0
                    if focus != .comeback || !week.isRecovery { #expect(long <= week.targetMeters * share + 500, "\(name) \(long)") }
                    #expect(long * 0.3 <= 150 * 60, "\(name)")
                    #expect(days.filter { [.threshold, .vo2max].contains($0.kind) }.count <= 2, "\(name)")
                    #expect(week.plannedMeters <= week.targetMeters + 1_000, "\(name) \(week.plannedMeters) \(week.targetMeters)")
                }
            }
        }
    }

    @Test func enduranceBuildsTheLongRun() {
        let plan = plan(.endurance)
        let own = plan.ownWeeks
        let summaries = TrainerEngine.cycleSummaries(plan)

        #expect(own.map(\.targetMeters).max() == 90_000)
        #expect(own.map { Int($0.longMeters / 1_000) } == [20, 21, 20, 15, 23, 26, 23, 17, 25, 29, 25, 19])
        #expect(summaries.allSatisfy { $0.sessions.count == 1 && $0.sessions[0].hasPrefix("VO2") == false })
        #expect(summaries.compactMap(\.strongLong) == [
            TrainerStrongLong(finish: .progressive, meters: 4_000),
            TrainerStrongLong(finish: .fastFinish, meters: 6_000),
            TrainerStrongLong(finish: .marathonBlocks, repeats: 2, meters: 3_000),
        ])
    }

    @Test func speedAlternatesThresholdAndShortReps() {
        let plan = plan(.speed, weeks: 8)
        let summaries = TrainerEngine.cycleSummaries(plan)

        #expect(plan.ownWeeks.map(\.targetMeters).max() == 76_000)
        #expect(Set(plan.ownWeeks.filter { !$0.isRecovery }.map(\.longMeters)).isSubset(of: [16_000, 17_000]))
        #expect(summaries.map(\.sessions.count) == Array(repeating: 2, count: 8))
        #expect(summaries.map { $0.sessions[0].hasPrefix("Limiar") } == [false, true, false, true, false, true, false, true])
        #expect(summaries.map { $0.sessions[1].hasPrefix("VO2") } == Array(repeating: true, count: 8), "\(summaries.map(\.sessions))")
        #expect(summaries.allSatisfy { $0.strongLong == nil })
    }

    @Test func theLadderStopsAtTheReferenceDistance() {
        func finishes(_ reference: Double) -> [TrainerLongFinish] {
            TrainerEngine.cycleSummaries(plan(.performance, weeks: 16, reference: reference)).compactMap(\.strongLong?.finish)
        }

        #expect(finishes(10_000) == [.progressive, .fastFinish, .fastFinish, .fastFinish])
        #expect(finishes(21_097.5) == [.progressive, .fastFinish, .marathonBlocks, .marathonBlocks])
    }

    @Test func theStrongPartIsNeverTheWholeLongRun() {
        for reference in [5_000.0, 10_000, 21_097.5] {
            for weeks in TrainerEngine.cycleLengths {
                let plan = plan(.performance, weeks: weeks, reference: reference)
                for week in plan.ownWeeks {
                    guard let long = workouts(plan, week).first(where: { $0.kind == .long }), let strong = TrainerEngine.strongLong(long) else { continue }
                    #expect(strong.strongMeters <= long.totalMeters * 0.3)
                    #expect((3_000...7_000).contains(strong.meters))
                    #expect(abs(long.steps.reduce(0) { $0 + $1.meters * Double($1.repeats) } - long.totalMeters) < 1)
                }
            }
        }
    }

    @Test func theLongRunStaysEasyWithoutTwoEasyDaysAfterIt() {
        let close: [Int: TrainerDayKind] = [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .easy, 6: .off, 7: .long]
        let tight = plan(.performance, longDay: 7, structure: close)
        let suggested = plan(.performance, longDay: 7)

        #expect(TrainerEngine.cycleSummaries(tight).allSatisfy { $0.strongLong == nil })
        #expect(tight.workouts.contains { $0.context == TrainerEngineText.longKeptEasy })
        #expect(TrainerEngine.cycleSummaries(suggested).compactMap(\.strongLong).count == 3)
        for long in suggested.workouts where long.kind == .long && TrainerEngine.strongLong(long) != nil {
            for offset in 1...2 {
                let next = suggested.workouts.first { $0.day == long.day.adding(days: offset) }
                #expect(![.threshold, .vo2max].contains(next?.kind))
            }
        }
    }

    @Test func movingAStrongLongCloseToAnotherWorkoutWarns() throws {
        let plan = plan(.performance)
        let long = try #require(plan.workouts.first { TrainerEngine.strongLong($0) != nil })
        let sunday = long.day.adding(days: 1)
        let warning = try #require(TrainerEngine.postponeWarning(plan: plan, postpone: TrainerLongPostpone(from: long.day, to: sunday), candidates: []))

        #expect(warning.text.contains("só um dia leve no meio"))
        let easy = try #require(plan.workouts.first { $0.kind == .long })
        #expect(TrainerEngine.postponeWarning(plan: plan, postpone: TrainerLongPostpone(from: easy.day, to: easy.day.adding(days: 1)), candidates: []) == nil)
    }

    @Test func reorganizingAWeekLooksAtTheNextOne() throws {
        let plan = plan(.performance)
        let long = try #require(plan.workouts.first { TrainerEngine.strongLong($0) != nil })
        var draft = try #require(TrainerEngine.reorderDraft(
            plan, strength: nil, today: long.day.isoWeekStart, doneDays: [], strengthDoneDays: []
        ))
        #expect(!TrainerEngine.reorderWarnings(plan, draft: draft).contains { $0.kind == .strongLongRest })
        let sunday = long.day.adding(days: 1)
        draft.slots[sunday] = draft.slots[long.day]
        draft.slots[long.day] = nil
        let warning = try #require(TrainerEngine.reorderWarnings(plan, draft: draft).first { $0.kind == .strongLongRest })
        #expect(warning.first == sunday)
        #expect(warning.second == sunday.adding(days: 2))
    }

    @Test func noEmphasisAddsStrongKilometers() {
        func strong(_ emphasis: TrainerEmphasis) -> Double {
            plan(.performance, emphasis: emphasis, peak: 85_000).workouts.flatMap(\.steps).filter(\.isMainWork).reduce(0) { $0 + $1.meters * Double($1.repeats) }
        }

        #expect(strong(.threshold) <= strong(.long))
        #expect(strong(.vo2) <= strong(.long), "\(strong(.vo2)) \(strong(.long))")
    }

    @Test func eachEmphasisChangesItsOwnWorkout() {
        func sessions(_ emphasis: TrainerEmphasis) -> [[String]] {
            TrainerEngine.cycleSummaries(plan(.performance, emphasis: emphasis, peak: 85_000)).map(\.sessions)
        }
        let base = sessions(.long)
        let threshold = sessions(.threshold)
        let vo2 = sessions(.vo2)

        #expect(base.map(\.last) == threshold.map(\.last))
        #expect(base.map(\.first) != threshold.map(\.first))
        #expect(base.map(\.last) != vo2.map(\.last))
        #expect(plan(.performance, emphasis: nil).workouts == plan(.performance, emphasis: .long).workouts)
    }

    @Test func newFormatsExplainThemselves() throws {
        let long = try #require(plan(.endurance).workouts.first { $0.variant == .marathonBlocksLong })
        let reason = try #require(TrainerEngine.reason(for: long))

        #expect(reason.format.contains("2 × 3 km mais fortes"))
        #expect(!reason.format.contains("prova") && !reason.pace.contains("prova"))
        let short = try #require(plan(.speed, weeks: 8).workouts.first { $0.variant == .shortReps })
        #expect(TrainerEngine.reason(for: short)?.purpose.contains("menos energia") == true)
    }

    @Test func oldPlansKeepTheirStrongLong() throws {
        var plan = plan(.performance)
        plan.longFinish = nil
        #expect(plan.longPlan.finish == .fastFinish)
        plan.workouts.removeAll { $0.variant == .fastFinish }
        #expect(plan.longPlan.finish == .progressive)
    }
}
