import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func easyPaceBand(plan: TrainerPlan?, history: TrainerHistory, today: Day) -> PaceBand? {
        if let paces = plan?.paces { return easyPaceBand(paces) }
        let since = today.adding(days: -C.paceWindowDays)
        guard history.runs.contains(where: { $0.day >= since && $0.day <= today && $0.meters > 0 }) else { return nil }
        return easyPaceBand(paces(history: history, today: today))
    }

    public static func timeEstimate(_ workout: TrainerWorkout, fallback: PaceBand?) -> RunTimeRange? {
        guard workout.kind != .off, workout.totalMeters > 0 else { return nil }
        return RunTimeEstimate.total(timedParts(workout, fallback: fallback).map(\.part), fallback: fallback)
    }

    static func timedParts(_ workout: TrainerWorkout, fallback: PaceBand?) -> [TrainerTimedPart] {
        let easy = workout.steps.first { $0.kind == .warmup }.flatMap(paceBand) ?? fallback
        var parts: [TrainerTimedPart] = []
        var covered = 0.0
        for step in workout.steps {
            let count = Double(max(step.repeats, 0))
            if let rest = step.restSeconds { parts.append(TrainerTimedPart(part: .fixed(seconds: rest * count), zone: nil)) }
            guard step.meters > 0 else { continue }
            let pace = paceBand(step) ?? (step.kind == .recovery ? (step.isStrides || workout.variant == .hillSprints ? walkBand : easy) : nil)
            parts.append(TrainerTimedPart(part: .distance(meters: step.meters * count, pace: pace), zone: TrainerZones.zone(step, in: workout)))
            covered += step.meters * count
        }
        if let descent = lastDescent(of: workout) {
            let pace = workout.variant == .hillSprints ? walkBand : easy
            parts.append(TrainerTimedPart(part: .distance(meters: descent.meters, pace: pace), zone: TrainerZones.zone(descent, in: workout)))
            covered += descent.meters
        }
        let remaining = workout.totalMeters - covered
        if remaining >= 1 {
            let pace = workout.steps.isEmpty ? band(low: workout.paceLow, high: workout.paceHigh) : easy
            parts.append(TrainerTimedPart(part: .distance(meters: remaining, pace: pace), zone: TrainerZonesConstants.easy))
        }
        return parts
    }

    static let walkBand = PaceBand(fastest: C.hillWalkPaceLow, slowest: C.hillWalkPaceHigh)

    static func easyPaceBand(_ paces: TrainerPaces) -> PaceBand {
        let range = band(paces.easy, C.easyBand)
        return PaceBand(fastest: range.low, slowest: range.high)
    }

    static func paceBand(_ step: TrainerStep) -> PaceBand? {
        band(low: step.paceLow, high: step.paceHigh)
    }

    static func band(low: Double?, high: Double?) -> PaceBand? {
        guard let low, let high, low > 0, high > 0 else { return nil }
        return PaceBand(fastest: low, slowest: high)
    }
}
