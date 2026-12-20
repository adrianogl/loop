import GarminAPI
import SwiftUI
import Insights

enum StrengthLegAdvice {
    static func text(_ today: TodayWorkoutSource?, leg: StrengthLegDay?) -> String? {
        guard let leg, let today else { return nil }
        switch today {
        case .garmin(let plan):
            let slow = PlannedBriefingBuilder.paceTarget(plan)?.slow
            switch PlannedBriefingBuilder.kind(plan) {
            case .intervals: return StrengthText.legIntervalsAdvice(leg, slowPace: slow, reps: plan.steps.first { $0.repeats > 1 }?.repeats)
            case .tempo: return StrengthText.legTempoAdvice(leg, slowPace: slow)
            case .long: return StrengthText.legLongAdvice(leg)
            case .easy: return nil
            }
        case .trainer(let row):
            switch row.workout.kind {
            case .vo2max: return StrengthText.legIntervalsAdvice(leg, slowPace: nil, reps: nil)
            case .threshold: return StrengthText.legTempoAdvice(leg, slowPace: nil)
            case .long: return StrengthText.legLongAdvice(leg)
            default: return nil
            }
        }
    }
}
