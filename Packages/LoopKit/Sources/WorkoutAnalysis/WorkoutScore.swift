import LoopCore
import FITReader

public func scoreWorkout(blocks: [WorkoutBlock], zones: HeartRateZones?, previous: [WorkoutOccurrence], course: CourseAdjustment? = nil) -> WorkoutScore? {
    guard !blocks.isEmpty else { return nil }
    let executed = executedBlocks(blocks, course: course)
    let prescribed = blocks.contains { $0.prescribed != nil }
    let hasHeartRate = blocks.contains { $0.avgHeartRate != nil }
    return combinedScore([
        executionItem(executed, prescribed: prescribed),
        intentItem(blocks, zones: zones, prescribed: prescribed, hasHeartRate: hasHeartRate),
        costItem(blocks, previous: previous, hasHeartRate: hasHeartRate),
    ])
}

func executedBlocks(_ blocks: [WorkoutBlock], course: CourseAdjustment?) -> [WorkoutBlock] {
    let forgiven = courseForgiven(blocks, adjustment: course)
    return blocks.enumerated().map { index, block in
        var block = block
        if forgiven.contains(index) { block.status = .inTarget }
        return block
    }
}

func combinedScore(_ items: [ScoreItem]) -> WorkoutScore? {
    let maximum = items.reduce(0) { $0 + $1.maximum }
    guard maximum > 0 else { return nil }
    let points = items.reduce(0) { $0 + $1.points }
    let value = Int((points / maximum * AnalysisConstants.scoreScale).rounded())
    let complete = items.allSatisfy { $0.maximum > 0 }
    return WorkoutScore(value: complete ? value : min(value, AnalysisConstants.incompleteScoreCap), items: items)
}

func absent(_ part: ScorePart, _ reason: ScoreReason) -> ScoreItem {
    ScoreItem(part: part, points: 0, maximum: 0, reason: reason)
}

private func isExecuted(_ block: WorkoutBlock) -> Bool {
    block.status != .notExecuted
}

private func executionItem(_ blocks: [WorkoutBlock], prescribed: Bool) -> ScoreItem {
    guard prescribed else { return absent(.execution, .noPrescription) }
    let facts = executionFacts(blocks)
    let total = facts.reduce(0) { $0 + $1.weight }
    guard total > 0 else { return absent(.execution, .noPrescription) }
    let points = facts.reduce(0) { $0 + $1.weight * $1.credit } / total * AnalysisConstants.executionWeight
    var losses: [ScoreReason: Double] = [:]
    for fact in facts {
        guard let reason = executionLoss(fact) else { continue }
        losses[reason, default: 0] += fact.weight
    }
    let reason = points < AnalysisConstants.executionWeight ? losses.max { $0.value < $1.value }?.key : nil
    return ScoreItem(part: .execution, points: points, maximum: AnalysisConstants.executionWeight, reason: reason)
}

private func executionLoss(_ fact: ScoreExecutionFact) -> ScoreReason? {
    switch fact.status {
    case .inTarget: nil
    case .incomplete: .incompleteStep
    case .notExecuted: .notExecuted
    default: fact.credit < 1 ? .blocksOffTarget : nil
    }
}

func executionFacts(_ blocks: [WorkoutBlock]) -> [ScoreExecutionFact] {
    let minor = minorBlockIndices(blocks)
    let effort = effortRepIndices(blocks)
    let targeted = blocks.indices.filter { index in
        let block = blocks[index]
        guard block.kind == .active, let step = block.prescribed else { return false }
        if minor.contains(index) && isExecuted(block) { return false }
        if effort.contains(index) { return true }
        if case .open = step.target { return false }
        return block.status != .noTarget
    }
    let pool = blocks.filter { $0.kind == .active && $0.prescribed != nil }
    return targeted.compactMap { index in
        let block = blocks[index]
        guard let step = block.prescribed else { return nil }
        return ScoreExecutionFact(
            block: index,
            status: block.status,
            weight: isExecuted(block) ? block.seconds : notExecutedSeconds(block, step: step, among: pool),
            credit: executionCredit(block, step: step)
        )
    }
}

private func executionCredit(_ block: WorkoutBlock, step: PrescribedStep) -> Double {
    switch block.status {
    case .inTarget, .noTarget: 1
    case .incomplete: executedFraction(block, step: step)
    case .faster: fasterCredit(block)
    default: 0
    }
}

private func executedFraction(_ block: WorkoutBlock, step: PrescribedStep) -> Double {
    switch step.duration {
    case let .distance(meters) where meters > 0:
        min(block.distance / meters, 1)
    case let .time(seconds) where seconds > 0:
        min(block.seconds / seconds, 1)
    default:
        0
    }
}

private func notExecutedSeconds(_ block: WorkoutBlock, step: PrescribedStep, among targeted: [WorkoutBlock]) -> Double {
    if case let .time(seconds) = step.duration { return seconds }
    let executed = targeted.filter(isExecuted)
    let sameStep = executed.filter { $0.prescribed?.index == step.index }
    let pool = sameStep.isEmpty ? executed : sameStep
    guard !pool.isEmpty else { return 0 }
    return pool.reduce(0) { $0 + $1.seconds } / Double(pool.count)
}

private func intentItem(_ blocks: [WorkoutBlock], zones: HeartRateZones?, prescribed: Bool, hasHeartRate: Bool) -> ScoreItem {
    guard prescribed else { return absent(.intent, .noPrescription) }
    guard hasHeartRate else { return absent(.intent, .noHeartRate) }
    guard let zones, zones.floors.count > AnalysisConstants.easyZoneNumber else { return absent(.intent, .noZones) }
    let facts = intentFacts(blocks, zones: zones)
    let total = facts.reduce(0) { $0 + $1.weight }
    guard total > 0 else { return absent(.intent, .noPrescription) }
    let points = facts.filter(\.isInside).reduce(0) { $0 + $1.weight } / total * AnalysisConstants.intentWeight
    var losses: [ScoreReason: Double] = [:]
    for fact in facts where !fact.isInside { losses[fact.lossReason, default: 0] += fact.weight }
    let reason = points < AnalysisConstants.intentWeight ? losses.max { $0.value < $1.value }?.key : nil
    return ScoreItem(part: .intent, points: points, maximum: AnalysisConstants.intentWeight, reason: reason)
}

func intentFacts(_ blocks: [WorkoutBlock], zones: HeartRateZones) -> [ScoreIntentFact] {
    guard zones.floors.count > AnalysisConstants.easyZoneNumber else { return [] }
    let ceiling = zones.floors[AnalysisConstants.easyZoneNumber] - 1
    let floor = zones.floors[AnalysisConstants.easyZoneNumber - 1]
    let light = isLightWorkout(blocks, zones: zones, ceiling: ceiling)
    return blocks.indices.compactMap { index in
        let block = blocks[index]
        guard block.kind != .recovery, isExecuted(block), block.seconds > 0, let heartRate = block.avgHeartRate else { return nil }
        guard block.kind == .active else {
            return ScoreIntentFact(
                block: index, heartRate: heartRate, minimum: nil, maximum: ceiling, isInside: heartRate <= ceiling,
                weight: block.seconds * BlockRoleConstants.easyPartsWeight, lossReason: .easyTooHard
            )
        }
        guard block.seconds >= BlockRoleConstants.heartRateMinimumSeconds else { return nil }
        return activeFact(index, block: block, heartRate: heartRate, light: light, ceiling: ceiling, floor: floor, zones: zones)
    }
}

private func activeFact(_ index: Int, block: WorkoutBlock, heartRate: Int, light: Bool, ceiling: Int, floor: Int, zones: HeartRateZones) -> ScoreIntentFact? {
    if light {
        return ScoreIntentFact(
            block: index, heartRate: heartRate, minimum: nil, maximum: ceiling, isInside: heartRate <= ceiling, weight: block.seconds, lossReason: .easyTooHard
        )
    }
    guard let step = block.prescribed else { return nil }
    switch step.target {
    case .open:
        return nil
    case .speed:
        return ScoreIntentFact(
            block: index, heartRate: heartRate, minimum: floor, maximum: nil, isInside: heartRate >= floor, weight: block.seconds, lossReason: .hardTooEasy
        )
    case .heartRateBpm, .heartRatePercentMax, .heartRateZone:
        guard block.status != .noTarget else { return nil }
        let range = heartRateRange(step.target, zones: zones)
        return ScoreIntentFact(
            block: index, heartRate: heartRate, minimum: range?.low, maximum: range?.high, isInside: block.status == .inTarget,
            weight: block.seconds, lossReason: .heartRateTargetMissed
        )
    }
}

public func heartRateRange(_ target: StepTarget, zones: HeartRateZones?) -> (low: Int, high: Int?)? {
    switch target {
    case .open, .speed:
        return nil
    case let .heartRateBpm(low, high):
        return (low, high > 0 ? high : nil)
    case let .heartRatePercentMax(low, high):
        guard let maximum = zones?.maxHeartRate else { return nil }
        return (Int((Double(low * maximum) / 100).rounded(.up)), high > 0 ? high * maximum / 100 : nil)
    case let .heartRateZone(number):
        guard let floors = zones?.floors, number >= 1, number <= floors.count else { return nil }
        return (floors[number - 1], number < floors.count ? floors[number] - 1 : nil)
    }
}

private func isLightWorkout(_ blocks: [WorkoutBlock], zones: HeartRateZones, ceiling: Int) -> Bool {
    !blocks.contains { block in
        guard block.kind == .active, let step = block.prescribed else { return false }
        return impliesAboveEasy(step.target, zones: zones, ceiling: ceiling)
    }
}

private func impliesAboveEasy(_ target: StepTarget, zones: HeartRateZones, ceiling: Int) -> Bool {
    switch target {
    case .open:
        false
    case .speed:
        true
    case let .heartRateBpm(low, high):
        (high > 0 ? high : low) > ceiling
    case let .heartRatePercentMax(low, high):
        zones.maxHeartRate.map { (high > 0 ? high : low) * $0 / 100 > ceiling } ?? false
    case let .heartRateZone(number):
        number > AnalysisConstants.easyZoneNumber
    }
}

func costItem(_ blocks: [WorkoutBlock], previous: [WorkoutOccurrence], hasHeartRate: Bool) -> ScoreItem {
    guard hasHeartRate, let current = efficiency(blocks) else { return absent(.cost, .noHeartRate) }
    let references = previous.compactMap { efficiency($0.blocks) }.sorted()
    guard !references.isEmpty else { return absent(.cost, .noHistory) }
    let reference = sortedMedian(references)
    guard reference > 0, current.isFinite else { return absent(.cost, .noHistory) }
    let ratio = current / reference - 1
    let share = min(max(AnalysisConstants.costMedianShare + ratio / (2 * AnalysisConstants.costSaturation), 0), 1)
    let reason: ScoreReason? =
        ratio >= AnalysisConstants.costReasonThreshold ? .moreEfficient
        : ratio <= -AnalysisConstants.costReasonThreshold ? .lessEfficient : nil
    return ScoreItem(part: .cost, points: share * AnalysisConstants.costWeight, maximum: AnalysisConstants.costWeight, reason: reason)
}

func efficiency(_ blocks: [WorkoutBlock]) -> Double? {
    efficiencyParts(blocks).map { $0.speed / $0.heartRate }
}

func efficiencyParts(_ blocks: [WorkoutBlock]) -> (speed: Double, heartRate: Double)? {
    let prescribed = blocks.contains { $0.prescribed != nil }
    let measured = blocks.filter { block in
        (!prescribed || (block.kind == .active && block.prescribed != nil))
            && isExecuted(block) && block.seconds > 0 && (block.avgHeartRate ?? 0) > 0
    }
    let seconds = measured.reduce(0) { $0 + $1.seconds }
    guard seconds > 0 else { return nil }
    let distance = measured.reduce(0) { $0 + WeatherAdjustment.mildSpeed($1.distance, factor: $1.conditionsFactor) }
    let heartRate = measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / seconds
    return (distance / seconds, heartRate)
}

func sortedMedian(_ sorted: [Double]) -> Double {
    let middle = sorted.count / 2
    return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
}
