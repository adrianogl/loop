import LoopCore

public func predictionHistory(distance: Double, efforts: [Effort], from: Day, to: Day) -> PredictionHistory {
    guard from <= to else { return PredictionHistory() }
    let steps = predictionSteps(distance: distance, efforts: efforts, on: (0...from.days(until: to)).map { from.adding(days: $0) })
    return PredictionHistory(
        points: steps.map { ($0.day, $0.seconds) },
        events: zip(steps, steps.dropFirst()).compactMap { predictionEvent(from: $0, to: $1, target: distance) }
    )
}

private func predictionEvent(from previous: PredictionStep, to step: PredictionStep, target: Double) -> PredictionEvent? {
    typealias C = PredictionSeriesConstants
    let change = step.seconds - previous.seconds
    guard previous.day.adding(days: 1) == step.day, abs(change) > max(step.seconds * C.eventFraction, C.minimumEventSeconds) else { return nil }
    let cause = C.causePriority.lazy.compactMap { kind in
        step.best.first { $0.kind == kind && isDecisive($0, in: step, target: target) }
    }.first
    return PredictionEvent(
        day: step.day, seconds: step.seconds, change: change, kind: cause?.kind,
        kilometers: cause.flatMap { $0.kind == .race ? $0.distance / C.metersPerKilometer : nil }
    )
}

private func isDecisive(_ effort: Effort, in step: PredictionStep, target: Double) -> Bool {
    effort.start == step.day && effort.day == step.day
        && blendedPrediction(step.best.filter { $0 != effort }, target: target, on: step.day) != step.seconds
}
