import Foundation
import LoopCore

public func riegel(seconds: Double, from: Double, to: Double, exponent: Double = 1.06) -> Double {
    seconds * pow(to / from, exponent)
}

public func raceEquivalent(seconds: Double, from: Double, to: Double) -> Double {
    riegel(seconds: seconds, from: from, to: to, exponent: raceExponent(from: from, to: to))
}

private func raceExponent(from: Double, to: Double) -> Double {
    guard from <= RaceConstants.halfRaceLimit, to > RaceConstants.halfRaceLimit else { return RaceConstants.riegelExponent }
    let share = min(1, log(to / RaceConstants.halfRaceLimit) / log(RaceConstants.marathonMeters / RaceConstants.halfRaceLimit))
    return RaceConstants.riegelExponent + (RaceConstants.marathonExponent - RaceConstants.riegelExponent) * share
}

public func predict(distance: Double, efforts: [Effort], on: Day) -> Double? {
    blendedPrediction(bestEfforts(efforts, for: distance, on: on), target: distance, on: on)
}

func blendedPrediction(_ best: [Effort], target: Double, on day: Day) -> Double? {
    let candidates = best.compactMap { effort in
        predictionWeight(effort, on: day, target: target).map {
            (kind: effort.kind, weight: $0, seconds: raceEquivalent(seconds: effort.seconds, from: effort.distance, to: target))
        }
    }
    func average(_ items: [(kind: EffortKind, weight: Double, seconds: Double)]) -> Double? {
        let total = items.reduce(0) { $0 + $1.weight }
        return total > 0 ? items.reduce(0) { $0 + $1.weight * $1.seconds } / total : nil
    }
    guard let base = average(candidates.filter { !RaceConstants.supportingKinds.contains($0.kind) }) else { return average(candidates) }
    return average(candidates.filter { !RaceConstants.supportingKinds.contains($0.kind) || $0.seconds < base })
}

public func bestEfforts(_ efforts: [Effort], for distance: Double, on: Day) -> [Effort] {
    var best: [EffortKind: (effort: Effort, predicted: Double)] = [:]
    for effort in efforts where predictionWeight(effort, on: on, target: distance) != nil {
        let predicted = raceEquivalent(seconds: effort.seconds, from: effort.distance, to: distance)
        if let current = best[effort.kind],
           !replaces(effort, predicted: predicted, current: current.effort, currentPredicted: current.predicted, target: distance) {
            continue
        }
        best[effort.kind] = (effort, predicted)
    }
    return best.values.map(\.effort).sorted { ($1.day, $0.kind.rawValue) < ($0.day, $1.kind.rawValue) }
}

func replaces(_ effort: Effort, predicted: Double, current: Effort, currentPredicted: Double, target: Double) -> Bool {
    if effort.kind == .race {
        let gap = distanceGap(effort.distance, target)
        let currentGap = distanceGap(current.distance, target)
        let tolerance = RaceConstants.sameRaceDistanceLogTolerance
        if gap < currentGap - tolerance { return true }
        if gap > currentGap + tolerance { return false }
    }
    if predicted != currentPredicted { return predicted < currentPredicted }
    return current.day < effort.day
}

private func distanceGap(_ distance: Double, _ target: Double) -> Double {
    abs(log(distance / target))
}

func predictionWeight(_ effort: Effort, on: Day, target: Double) -> Double? {
    guard effort.distance > 0, effort.seconds > 0, effort.isActive(on: on) else { return nil }
    let age = Double(effort.day.days(until: on))
    let window = effort.kind == .race ? RaceConstants.raceEffortWindowDays : RaceConstants.effortWindowDays
    guard age >= 0, age < window else { return nil }
    let endurance = RaceConstants.distanceWeightFactors.first { target >= $0.minimumMeters }?.factors[effort.kind] ?? 1
    let weight = (RaceConstants.kindWeight[effort.kind] ?? 0) * endurance * (1 - age / window)
    return weight > 0 ? weight : nil
}

public func assessGoal(goalSeconds: Double, predictionSeconds: Double) -> GoalAssessment? {
    guard goalSeconds.isFinite, predictionSeconds.isFinite, goalSeconds > 0, predictionSeconds > 0 else { return nil }
    let gap = (predictionSeconds - goalSeconds) / predictionSeconds
    if gap > RaceConstants.aggressiveGap { return .aggressive }
    if gap > RaceConstants.challengingGap { return .challenging }
    return .easy
}

public func longRunTarget(raceDistance: Double) -> Double {
    if raceDistance <= RaceConstants.shortRaceLimit { return raceDistance }
    if raceDistance <= RaceConstants.halfRaceLimit { return raceDistance * RaceConstants.halfLongRunShare }
    return raceDistance * RaceConstants.fullLongRunShare
}
