import LoopCore
import FITReader

public func hasPrescription(_ structure: WorkoutStructure) -> Bool {
    guard let steps = structure.prescription?.steps else { return false }
    return steps.contains { !isRepeat($0) }
}

public func buildBlocks(_ structure: WorkoutStructure, zones: HeartRateZones?) -> [WorkoutBlock] {
    guard hasPrescription(structure), let prescription = structure.prescription else {
        return freeRunBlocks(structure.laps, zones: zones)
    }
    let groups = groupByStep(structure.laps.filter { !isStray($0) })
    let expected = unroll(openingShortHeartRateSteps(prescription.steps, groups: groups))
    var labeler = BlockLabeler()
    var blocks: [WorkoutBlock] = []
    var cursor = 0
    var extras = 0

    for group in groups {
        if group.extra {
            if cursor >= expected.count || blocks.isEmpty {
                for lap in group.laps {
                    extras += 1
                    blocks.append(makeBlock(kind: .cooldown, ordinal: extras, label: "\(AnalysisConstants.extraLabel) \(extras)", prescribed: nil, laps: [lap], zones: zones))
                }
            } else {
                let previous = blocks.removeLast()
                blocks.append(makeBlock(kind: previous.kind, ordinal: previous.ordinal, label: previous.label, prescribed: previous.prescribed, laps: previous.laps + group.laps, zones: zones, strides: previous.strides))
            }
            continue
        }
        guard let match = expected[cursor...].firstIndex(where: { $0.step.index == group.stepIndex }) else {
            let kind = blockKind(group.laps.first?.intensity ?? .active)
            let (ordinal, label) = labeler.next(kind: kind, insideRepeat: false)
            blocks.append(makeBlock(kind: kind, ordinal: ordinal, label: label, prescribed: nil, laps: group.laps, zones: zones))
            continue
        }
        for skipped in expected[cursor..<match] {
            blocks.append(block(for: skipped, laps: [], labeler: &labeler, zones: zones))
        }
        let repetitions = splitAcrossRepetitions(group.laps, step: expected[match].step, available: consecutiveRepetitions(expected, from: match))
        for (offset, laps) in repetitions.enumerated() {
            blocks.append(block(for: expected[match + offset], laps: laps, labeler: &labeler, zones: zones))
        }
        cursor = match + repetitions.count
    }
    for remaining in expected[cursor...] {
        blocks.append(block(for: remaining, laps: [], labeler: &labeler, zones: zones))
    }
    return relaxTrailingRecovery(blocks, zones: zones)
}

func isTrailingRecovery(_ blocks: [WorkoutBlock], at position: Int) -> Bool {
    guard blocks[position].kind == .recovery, blocks[position].prescribed != nil else { return false }
    return !blocks[(position + 1)...].contains { $0.prescribed != nil && ($0.kind == .active || $0.kind == .cooldown) }
}

private func relaxTrailingRecovery(_ blocks: [WorkoutBlock], zones: HeartRateZones?) -> [WorkoutBlock] {
    blocks.indices.map { position in
        var block = blocks[position]
        guard block.status == .incomplete, isTrailingRecovery(blocks, at: position), let step = block.prescribed else { return block }
        block.status = targetStatus(step.target, avgSpeed: block.avgSpeed, avgHeartRate: block.avgHeartRate, zones: zones)
        return block
    }
}

private struct BlockLabeler {
    private var counters: [String: Int] = [:]

    mutating func next(kind: BlockKind, insideRepeat: Bool, strides: Bool = false) -> (ordinal: Int, label: String) {
        let prefix: String
        switch kind {
        case .warmup: prefix = AnalysisConstants.warmupLabel
        case .cooldown: prefix = AnalysisConstants.cooldownLabel
        case .recovery: prefix = strides ? AnalysisConstants.stridesRecoveryLabel : AnalysisConstants.recoveryLabel
        case .active:
            prefix = strides ? AnalysisConstants.stridesLabel
                : insideRepeat ? AnalysisConstants.repeatActiveLabel : AnalysisConstants.activeLabel
        }
        let ordinal = (counters[prefix] ?? 0) + 1
        counters[prefix] = ordinal
        switch kind {
        case .warmup, .cooldown: return (ordinal, prefix)
        case .active, .recovery: return (ordinal, "\(prefix) \(ordinal)")
        }
    }
}

private func isRepeat(_ step: PrescribedStep) -> Bool {
    if case .repeatSteps = step.duration { return true }
    return false
}

private func unroll(_ steps: [PrescribedStep]) -> [ExpectedStep] {
    var expanded: [ExpectedStep] = []
    var firstPosition: [Int: Int] = [:]
    for step in steps {
        guard case let .repeatSteps(fromIndex, count) = step.duration else {
            firstPosition[step.index] = firstPosition[step.index] ?? expanded.count
            expanded.append(ExpectedStep(step: step, insideRepeat: false))
            continue
        }
        guard let start = firstPosition[fromIndex], start < expanded.count else { continue }
        let strides = areStrides(expanded[start...].map(\.step), count: count)
        for position in start..<expanded.count {
            expanded[position].insideRepeat = true
            expanded[position].strides = strides
        }
        let body = Array(expanded[start...])
        for _ in 1..<max(count, 1) {
            expanded.append(contentsOf: body)
        }
    }
    return expanded
}

private func areStrides(_ body: [PrescribedStep], count: Int) -> Bool {
    var meters: [Double] = []
    for step in body where step.intensity == .active {
        guard case let .distance(rep) = step.duration, rep <= WorkoutKindConstants.stridesMaxRepMeters else { return false }
        meters.append(rep * Double(max(count, 1)))
    }
    return !meters.isEmpty && meters.reduce(0, +) <= WorkoutKindConstants.stridesMaxTotalMeters
}

private func consecutiveRepetitions(_ expected: [ExpectedStep], from start: Int) -> Int {
    let index = expected[start].step.index
    return expected[start...].prefix { $0.step.index == index }.count
}

private func splitAcrossRepetitions(_ laps: [LapSummary], step: PrescribedStep, available: Int) -> [[LapSummary]] {
    guard available > 1 else { return [laps] }
    var repetitions: [[LapSummary]] = []
    var current: [LapSummary] = []
    for lap in laps {
        current.append(lap)
        if repetitions.count < available - 1, reachesDuration(current, step: step) {
            repetitions.append(current)
            current = []
        }
    }
    if !current.isEmpty { repetitions.append(current) }
    return repetitions
}

private func reachesDuration(_ laps: [LapSummary], step: PrescribedStep) -> Bool {
    switch step.duration {
    case let .distance(meters):
        laps.reduce(0) { $0 + $1.distance } >= meters * AnalysisConstants.completionRatio
    case let .time(seconds):
        laps.reduce(0) { $0 + $1.timerSeconds } >= seconds * AnalysisConstants.completionRatio
    case .open, .repeatSteps:
        true
    }
}

private func isStray(_ lap: LapSummary) -> Bool {
    lap.stepIndex == nil
        && (lap.trigger == AnalysisConstants.sessionEndTrigger || lap.timerSeconds < AnalysisConstants.minimumStraySeconds)
}

private func groupByStep(_ laps: [LapSummary]) -> [LapGroup] {
    var groups: [LapGroup] = []
    for lap in laps {
        let orphan = lap.stepIndex == nil
        if let last = groups.indices.last, groups[last].extra == orphan, orphan || groups[last].stepIndex == lap.stepIndex {
            groups[last].laps.append(lap)
        } else {
            groups.append(LapGroup(stepIndex: lap.stepIndex, laps: [lap], extra: orphan && !groups.isEmpty))
        }
    }
    return groups
}

private func openingShortHeartRateSteps(_ steps: [PrescribedStep], groups: [LapGroup]) -> [PrescribedStep] {
    steps.map { step in
        guard step.intensity == .active, isHeartRateTarget(step.target) else { return step }
        let reps = groups.filter { !$0.extra && $0.stepIndex == step.index }
        let laps = reps.flatMap(\.laps)
        let seconds = laps.reduce(0) { $0 + $1.timerSeconds }
        let meters = laps.reduce(0) { $0 + $1.distance }
        guard isShortRep(step, seconds: seconds, meters: meters, reps: reps.count) else { return step }
        var step = step
        step.target = .open
        return step
    }
}

private func isHeartRateTarget(_ target: StepTarget) -> Bool {
    switch target {
    case .heartRateBpm, .heartRatePercentMax, .heartRateZone: true
    case .open, .speed: false
    }
}

private func blockKind(_ intensity: StepIntensity) -> BlockKind {
    switch intensity {
    case .warmup: .warmup
    case .cooldown: .cooldown
    case .recovery, .rest: .recovery
    case .active, .other: .active
    }
}

private func block(for expected: ExpectedStep, laps: [LapSummary], labeler: inout BlockLabeler, zones: HeartRateZones?) -> WorkoutBlock {
    let kind = blockKind(expected.step.intensity)
    let (ordinal, label) = labeler.next(kind: kind, insideRepeat: expected.insideRepeat, strides: expected.strides)
    return makeBlock(kind: kind, ordinal: ordinal, label: label, prescribed: expected.step, laps: laps, zones: zones, strides: expected.strides)
}

private func freeRunBlocks(_ laps: [LapSummary], zones: HeartRateZones?) -> [WorkoutBlock] {
    laps.enumerated().map { offset, lap in
        let ordinal = offset + 1
        return makeBlock(
            kind: .active,
            ordinal: ordinal,
            label: "\(AnalysisConstants.freeRunLabel) \(ordinal)",
            prescribed: nil,
            laps: [lap],
            zones: zones
        )
    }
}

private func makeBlock(
    kind: BlockKind,
    ordinal: Int,
    label: String,
    prescribed: PrescribedStep?,
    laps: [LapSummary],
    zones: HeartRateZones?,
    strides: Bool = false
) -> WorkoutBlock {
    let seconds = laps.reduce(0) { $0 + $1.timerSeconds }
    let distance = laps.reduce(0) { $0 + $1.distance }
    let avgSpeed = seconds > 0 ? distance / seconds : nil
    let avgHeartRate = weightedHeartRate(laps)
    let maxHeartRate = laps.compactMap(\.maxHeartRate).max()
    return WorkoutBlock(
        kind: kind,
        ordinal: ordinal,
        label: label,
        prescribed: prescribed,
        laps: laps,
        seconds: seconds,
        distance: distance,
        avgSpeed: avgSpeed,
        avgHeartRate: avgHeartRate,
        maxHeartRate: maxHeartRate,
        dominantZone: avgHeartRate.flatMap { zone(of: $0, zones: zones) },
        status: status(prescribed: prescribed, hasLaps: !laps.isEmpty, seconds: seconds, distance: distance, avgSpeed: avgSpeed, avgHeartRate: avgHeartRate, zones: zones),
        strides: strides
    )
}

private func weightedHeartRate(_ laps: [LapSummary]) -> Int? {
    let measured = laps.filter { $0.avgHeartRate != nil }
    guard !measured.isEmpty else { return nil }
    let totalSeconds = measured.reduce(0) { $0 + $1.timerSeconds }
    guard totalSeconds > 0 else {
        let sum = measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) }
        return Int((sum / Double(measured.count)).rounded())
    }
    let weighted = measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.timerSeconds }
    return Int((weighted / totalSeconds).rounded())
}

func zone(of heartRate: Int, zones: HeartRateZones?) -> Int? {
    guard let floors = zones?.floors else { return nil }
    let zone = floors.filter { $0 <= heartRate }.count
    return zone > 0 ? zone : nil
}

private func status(
    prescribed: PrescribedStep?,
    hasLaps: Bool,
    seconds: Double,
    distance: Double,
    avgSpeed: Double?,
    avgHeartRate: Int?,
    zones: HeartRateZones?
) -> BlockStatus {
    guard let prescribed else { return hasLaps ? .noTarget : .notExecuted }
    guard hasLaps else { return .notExecuted }
    switch prescribed.duration {
    case let .distance(meters) where distance < meters * AnalysisConstants.completionRatio:
        return .incomplete
    case let .time(target) where seconds < target * AnalysisConstants.completionRatio:
        return .incomplete
    default:
        break
    }
    return targetStatus(prescribed.target, avgSpeed: avgSpeed, avgHeartRate: avgHeartRate, zones: zones)
}

func targetStatus(_ target: StepTarget, avgSpeed: Double?, avgHeartRate: Int?, zones: HeartRateZones?) -> BlockStatus {
    switch target {
    case .open:
        return .noTarget
    case let .speed(low, high):
        guard let avgSpeed else { return .noTarget }
        return speedStatus(avgSpeed, low: low, high: high)
    case let .heartRateBpm(low, high):
        return heartRateStatus(avgHeartRate, low: Double(low), high: high > 0 ? Double(high) : nil)
    case let .heartRatePercentMax(low, high):
        guard let max = zones?.maxHeartRate else { return .noTarget }
        return heartRateStatus(avgHeartRate, low: Double(low * max) / 100, high: high > 0 ? Double(high * max) / 100 : nil)
    case let .heartRateZone(number):
        guard let floors = zones?.floors, number >= 1, number <= floors.count else { return .noTarget }
        let high = number < floors.count ? Double(floors[number] - 1) : nil
        return heartRateStatus(avgHeartRate, low: Double(floors[number - 1]), high: high)
    }
}

func speedStatus(_ speed: Double, low: Double, high: Double) -> BlockStatus {
    guard speed > 0 else { return low > 0 ? .slower : .inTarget }
    let pace = displayedPace(speed)
    if high > 0, pace < displayedPace(high) { return .faster }
    if low > 0, pace > displayedPace(low) { return .slower }
    return .inTarget
}

private func displayedPace(_ speed: Double) -> Double {
    (AnalysisConstants.metersPerKilometer / speed).rounded()
}

private func heartRateStatus(_ heartRate: Int?, low: Double, high: Double?) -> BlockStatus {
    guard let heartRate else { return .noTarget }
    let value = Double(heartRate)
    if let high, value > high { return .aboveTarget }
    if value < low { return .belowTarget }
    return .inTarget
}
