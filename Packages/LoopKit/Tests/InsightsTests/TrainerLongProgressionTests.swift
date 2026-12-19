import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerLongProgressionTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var halfMarathon: TrainerTarget {
        TrainerTarget(kind: .race, name: "Meia maratona", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
    }

    private func run(_ id: Int64, _ day: Day, km: Double, pace: Double = 335, kind: RunKind = .long) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * pace, kind: kind)
    }

    private func history(extra: [TrainerRun] = []) -> TrainerHistory {
        var runs: [TrainerRun] = []
        for week in 1...4 {
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            runs.append(run(base + 1, start, km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 2, start.adding(days: 1), km: 10, pace: 262, kind: .tempo))
            runs.append(run(base + 3, start.adding(days: 2), km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 4, start.adding(days: 5), km: Double(18 - week), pace: 335, kind: .long))
        }
        return TrainerHistory(runs: runs + extra, predictions: [10_000: 2_580, 5_000: 1_230])
    }

    private func plan(stage: Int = 1) -> TrainerPlan {
        var created = TrainerEngine.create(
            target: halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: history(),
            today: monday, now: now, longMode: .blocks
        )
        created.longStage = stage
        return created
    }

    private func longWorkout(_ plan: TrainerPlan, weekOffset: Int = 0) -> TrainerWorkout {
        plan.workouts.first { $0.day == monday.adding(days: 5 + 7 * weekOffset) }!
    }

    private func closed(
        _ plan: TrainerPlan, id: Int64, weekOffset: Int = 0, onTarget: Int? = nil, total: Int? = nil,
        fadeKm: Int? = nil, drift: Double? = nil
    ) -> TrainerRun {
        let workout = longWorkout(plan, weekOffset: weekOffset)
        var done = run(id, workout.day, km: workout.totalMeters / 1_000)
        done.pauses = TrainerEngine.plannedPauses(of: workout)
        done.activeOnTarget = onTarget
        done.activeTotal = total
        done.fadeKm = fadeKm
        done.driftPercent = drift
        return done
    }

    private func veryGood(_ plan: TrainerPlan, id: Int64, drift: Double? = 3) -> TrainerRun {
        let blocks = TrainerEngine.blockSizes(of: longWorkout(plan)).count
        return closed(plan, id: id, onTarget: blocks, total: blocks, drift: drift)
    }

    private func missed(_ plan: TrainerPlan, id: Int64, weekOffset: Int = 0) -> TrainerRun {
        var done = closed(plan, id: id, weekOffset: weekOffset)
        done.meters = 2_000
        return done
    }

    private func outcome(_ plan: TrainerPlan, _ done: TrainerRun) -> TrainerLongOutcome {
        TrainerEngine.closeLongBlocks(plan: plan, workouts: [longWorkout(plan)], history: history(extra: [done]))
    }

    private func recovery(_ plan: TrainerPlan, weekOffset: Int = 0) -> TrainerPlan {
        var light = plan
        let start = longWorkout(plan, weekOffset: weekOffset).day.isoWeekStart
        light.weeks = light.weeks.map { week in
            var copy = week
            if week.start == start { copy.isRecovery = true }
            return copy
        }
        return light
    }

    @Test func goodLongRunAdvancesOneStage() {
        let current = plan()
        let result = outcome(current, closed(current, id: 901))
        #expect(result.long.stage == 2)
        #expect(result.long.streak == 0)
        #expect(result.sentences.last == TrainerEngineText.longAdvanced(longWorkout(current).day, to: 2))
    }

    @Test func veryGoodLongRunJumpsTwoStages() {
        let current = plan()
        let result = outcome(current, veryGood(current, id: 902))
        #expect(result.long.stage == 3)
        #expect(result.sentences.last == TrainerEngineText.longJumped(longWorkout(current).day, to: 3))
        #expect(result.changes.contains { $0.before?.contains("etapa 1") == true && $0.after?.contains("etapa 3") == true })
    }

    @Test func withoutHeartRateDriftTheLongRunOnlyAdvancesOne() {
        let current = plan()
        #expect(outcome(current, veryGood(current, id: 903, drift: nil)).long.stage == 2)
    }

    @Test func driftAtTheNormalLimitDoesNotJump() {
        let current = plan()
        #expect(outcome(current, veryGood(current, id: 904, drift: 5)).long.stage == 2)
        #expect(outcome(current, veryGood(current, id: 905, drift: 4.9)).long.stage == 3)
    }

    @Test func blockOffTargetOrFadeDoesNotJump() {
        let current = plan()
        let blocks = TrainerEngine.blockSizes(of: longWorkout(current)).count
        let offTarget = closed(current, id: 906, onTarget: blocks - 1, total: blocks, drift: 3)
        #expect(outcome(current, offTarget).long.stage == 2)
        let faded = closed(current, id: 907, onTarget: blocks, total: blocks, fadeKm: 12, drift: 3)
        #expect(outcome(current, faded).long.stage == 2)
        let withoutBlocks = closed(current, id: 908, drift: 3)
        #expect(outcome(current, withoutBlocks).long.stage == 2)
    }

    @Test func jumpStopsAtTheLastStage() {
        let current = plan(stage: TrainerEngine.longStageCount - 1)
        let result = outcome(current, veryGood(current, id: 909))
        #expect(result.long.stage == TrainerEngine.longStageCount)
        #expect(result.sentences.last == TrainerEngineText.longAdvanced(longWorkout(current).day, to: TrainerEngine.longStageCount))
    }

    @Test func recoveryWeekCountsToAdvance() {
        let current = recovery(plan())
        #expect(outcome(current, closed(current, id: 910)).long.stage == 2)
    }

    @Test func recoveryWeekCountsToGoBack() {
        var current = recovery(plan(stage: 3))
        current.longStageMisses = 1
        let result = outcome(current, missed(current, id: 911))
        #expect(result.long.stage == 2)
        #expect(result.long.misses == 0)
    }

    @Test func convertsTheOldStageNumbering() {
        let converted = (1...6).map(TrainerEngine.convertedLongStage)
        #expect(converted == [1, 2, 2, 3, 4, 4])
    }

    @Test func nextStageTextMentionsTheJumpOnlyWhenItFits() {
        let first = TrainerEngine.longNextText(long: TrainerLongPlan(mode: .blocks, stage: 1), meters: 20_000)
        #expect(first == "Fechando este, a etapa 2 tira uma pausa: 7 + 7 + 6 km, parado 1:00. Muito bom (blocos no alvo, sem queda e FC estável) pula para a etapa 3.")
        let third = TrainerEngine.longNextText(long: TrainerLongPlan(mode: .blocks, stage: 3), meters: 20_000)
        #expect(third.hasPrefix("Fechando este, a etapa 4 vira contínuo"))
        #expect(!third.contains("pula"))
        let last = TrainerEngine.longNextText(long: TrainerLongPlan(mode: .blocks, stage: 4), meters: 20_000)
        #expect(last == "Fechando este, o plano sugere trocar o longão para contínuo.")
    }

    @Test func reviewConvertsAClosingSavedWithTheOldNumbering() throws {
        let start = plan()
        let first = closed(start, id: 912)
        var afterFirst = TrainerEngine.adjust(start, history: history(extra: [first]), today: monday.adding(days: 6), now: now, trigger: .weekEnded(1))
        let index = try #require(afterFirst.versions.lastIndex { $0.trigger == .weekEnded(1) })
        var legacy = try #require(afterFirst.versions[index].closing)
        #expect(legacy.longStageScale == TrainerEngine.longStageCount)
        legacy.longStageScale = nil
        legacy.longStage = 3
        afterFirst.versions[index].closing = legacy

        let reviewed = try #require(TrainerEngine.reviewedLong(afterFirst, history: history(extra: [first])))

        #expect(reviewed.stage == 3)
        #expect(reviewed.streak == 0)
    }

    @Test func refreshFromTheOldRulesConvertsTheSavedStage() throws {
        var old = plan(stage: 5)
        old.rulesVersion = 4

        let refreshed = try #require(TrainerEngine.refreshingRules(old, history: history(), today: monday, now: now))

        #expect(refreshed.longStage == 4)
        #expect(refreshed.versions.last?.summary == TrainerEngineText.longReviewed(stage: 4))
        #expect(refreshed.rulesVersion == TrainerEngineConstants.prescriptionRulesVersion)

        var unchanged = plan(stage: 2)
        unchanged.rulesVersion = 4
        let kept = try #require(TrainerEngine.refreshingRules(unchanged, history: history(), today: monday, now: now))
        #expect(kept.longStage == 2)
        #expect(kept.versions.last?.summary == TrainerEngineText.rulesRefreshed)
    }
}
