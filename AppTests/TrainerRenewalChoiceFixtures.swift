import Foundation
import Insights
import LoopCore
@testable import loop

enum TrainerRenewalChoiceFixtures {
    static func plan(verdict: TrainerCycleVerdict, first: Day) -> TrainerPlan {
        let isReduced = verdict == .decrease
        let start = isReduced ? 64_000.0 : 72_000
        let peak = isReduced ? 76_000.0 : 85_000
        let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)
        var plan = TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Performance", cycle: TrainerCycleSettings(
                focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000, emphasis: .long,
                emphasisCause: .regularity
            )),
            structure: TrainerEngine.suggestedStructure(days), strength: [], history: TrainerHistory(runs: []), today: first, now: .now,
            startMeters: start, peakMeters: peak, dayPreference: days, paceOverrides: [.easy: 300, .long: 300, .threshold: 250]
        )
        plan.cycleNumber = 2
        plan.cycleRecords = [TrainerCycleRecord(
            number: 1, focus: .performance, first: first.adding(days: -84), last: first.adding(days: -1), startMeters: 72_000, peakMeters: 85_000,
            doneShare: isReduced ? 0.71 : 0.84, verdict: verdict,
            reason: isReduced
                ? "Cumpriu 71% do volume do ciclo. O pico desce de 85 km para 76 km porque faltou volume."
                : "Cumpriu 84% do volume do ciclo. O pico fica em 85 km porque faltaram corridas.",
            emphasis: .long, missedRuns: isReduced ? nil : TrainerMissedRuns(done: 60, total: 72, needed: 65)
        )]
        return plan
    }
}
