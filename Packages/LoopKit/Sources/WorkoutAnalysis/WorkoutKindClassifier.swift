import FITReader
import Foundation
import Storage

private typealias C = WorkoutKindConstants

public func classifyRun(_ record: ActivityRecord, longGoalKm: Double?, isRace: Bool = false) -> RunKind {
    let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
    let steps = structure?.prescription?.steps ?? []
    let names = workoutNames(record, structure: structure)
    let text = normalized(names)
    let strides = repeatsAreStrides(steps)
    if isRace { return .race }
    if !strides, steps.contains(where: { isRepeat($0.duration) }) {
        if mentions(text, C.longWords) { return .long }
        if mentions(text, C.racePaceWords) { return .intervals }
        let threshold = mentions(text, C.thresholdRepeatWords) || steps.contains { $0.intensity == .active && isThresholdZone($0.target) }
        return threshold && !mentions(text, C.intervalWords) ? .tempo : .intervals
    }
    if mentions(text, C.racePaceWords) { return .intervals }
    if mentions(text, C.raceWords) { return .race }
    if mentions(text, C.intervalWords) { return .intervals }
    if mentions(text, C.longWords) { return .long }
    if mentions(text, C.tempoWords) { return .tempo }
    if mentions(text, C.easyWords) { return .easy }
    if steps.contains(where: { $0.intensity == .active && isHardZone($0.target) }) { return .tempo }
    let meters = record.distance ?? 0
    if !strides, hasRepeatedActiveLaps(structure?.laps ?? []) { return .intervals }
    if isLongRun(name: names, distanceMeters: meters, goalKm: longGoalKm) { return .long }
    return .easy
}

public func effortGroup(_ record: ActivityRecord) -> EffortGroup? {
    let kind = classifyRun(record, longGoalKm: nil)
    guard kind != .race, !isMarathonPaceByName(record) else { return nil }
    let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
    let text = normalized(workoutNames(record, structure: structure))
    if mentions(text, C.longWords) { return .long }
    switch kind {
    case .tempo: return mentions(text, C.sustainedThresholdWords) ? .threshold : nil
    case .easy, .long:
        if mentions(text, C.easyWords) { return .easy }
        return kind == .long ? .long : nil
    case .intervals, .race: return nil
    }
}

func isContinuousByName(_ record: ActivityRecord, structure: WorkoutStructure) -> Bool {
    mentions(normalized(workoutNames(record, structure: structure)), C.longWords + C.easyWords)
}

func isVO2ByName(_ record: ActivityRecord, structure: WorkoutStructure) -> Bool {
    mentions(normalized(workoutNames(record, structure: structure)), C.intervalWords + C.vo2Words)
}

public func isVO2SessionByName(_ record: ActivityRecord) -> Bool {
    let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
    let text = normalized(workoutNames(record, structure: structure))
    return mentions(text, C.intervalWords + C.vo2Words) && !mentions(text, C.shortRepsWords)
}

public func isMarathonPaceByName(_ record: ActivityRecord) -> Bool {
    let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
    let text = normalized(workoutNames(record, structure: structure))
    return mentions(text, C.marathonWords) && !mentions(text, C.halfMarathonWords)
}

private func workoutNames(_ record: ActivityRecord, structure: WorkoutStructure?) -> String {
    [record.workoutName, structure?.prescription?.name, record.name].compactMap { $0 }.joined(separator: " ")
}

public func isLongRun(name: String, distanceMeters: Double, goalKm: Double?) -> Bool {
    let text = normalized(name)
    if mentions(text, C.longWords) { return true }
    if mentions(text, C.intervalWords + C.easyWords) { return false }
    let minimum = max((goalKm ?? 0) * 1_000 * C.longShare, C.longMinimumMeters)
    return distanceMeters >= minimum
}

private func normalized(_ text: String) -> String {
    text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
}

private func mentions(_ text: String, _ words: [String]) -> Bool {
    words.contains { text.contains($0) }
}

private func isRepeat(_ duration: StepDuration) -> Bool {
    if case .repeatSteps = duration { return true }
    return false
}

private func repeatsAreStrides(_ steps: [PrescribedStep]) -> Bool {
    var meters: [Double] = []
    for step in steps {
        guard case let .repeatSteps(from, count) = step.duration else { continue }
        for child in steps where child.index >= from && child.index < step.index && child.intensity == .active {
            guard case let .distance(rep) = child.duration, rep <= C.stridesMaxRepMeters else { return false }
            meters.append(rep * Double(count))
        }
    }
    return !meters.isEmpty && meters.reduce(0, +) <= C.stridesMaxTotalMeters
}

private func isHardZone(_ target: StepTarget) -> Bool {
    if case .heartRateZone(let zone) = target { return zone >= C.tempoZone }
    return false
}

private func isThresholdZone(_ target: StepTarget) -> Bool {
    if case .heartRateZone(let zone) = target { return zone == C.tempoZone }
    return false
}

private func hasRepeatedActiveLaps(_ laps: [LapSummary]) -> Bool {
    laps.filter { $0.intensity == .active }.count >= C.intervalActiveLaps
        && laps.filter { $0.intensity == .recovery }.count >= C.intervalRecoveryLaps
}
