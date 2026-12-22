import FITReader
import LoopCore

private typealias C = SessionEffortReviewConstants

public func reviewSessionEffort(
    blocks: [WorkoutBlock], samples: [FITSample], zones: HeartRateZones?, zoneForPace: (Double) -> Int?
) -> SessionEffortReview? {
    let slices = sessionEffortSlices(samples)
    guard let last = slices.last else { return nil }
    let planned = blocks.contains { $0.prescribed != nil }
    guard planned else {
        return continuousReview([], window: 0 ... .infinity, slices: slices, planned: false)
    }
    let positions = mainPositions(blocks)
    let mains = sessionEffortBlocks(blocks, positions: positions, runEnd: last.start + last.seconds, zones: zones, zoneForPace: zoneForPace)
    guard let first = mains.first(where: \.executed), let final = mains.last(where: \.executed) else {
        return continuousReview([], window: 0 ... .infinity, slices: slices, planned: true)
    }
    if mains.count == 1 || isSplitContinuous(mains, positions: positions) {
        return continuousReview(mains, window: first.start ... final.end, slices: slices, planned: true)
    }
    return blocksReview(mains, slices: slices)
}

private func mainPositions(_ blocks: [WorkoutBlock]) -> [Int] {
    let active = blocks.indices.filter { blocks[$0].kind == .active && !blocks[$0].strides && blocks[$0].prescribed != nil }
    let main = active.filter { !isStrideSized(blocks[$0]) }
    return main.isEmpty ? active : main
}

private func isStrideSized(_ block: WorkoutBlock) -> Bool {
    guard case let .distance(meters)? = block.prescribed?.duration else { return false }
    return meters <= WorkoutKindConstants.stridesMaxRepMeters
}

private func sessionEffortBlocks(
    _ blocks: [WorkoutBlock], positions: [Int], runEnd: Double, zones: HeartRateZones?, zoneForPace: (Double) -> Int?
) -> [SessionEffortBlock] {
    positions.enumerated().map { index, position in
        let block = blocks[position]
        let start = block.laps.first?.startOffset ?? 0
        let next = blocks[(position + 1)...].lazy.compactMap { $0.laps.first?.startOffset }.first
        let short = isShort(block)
        let zone = short ? nil : targetZone(block.prescribed?.target, zoneForPace: zoneForPace)
        return SessionEffortBlock(
            block: block, ordinal: index + 1, start: start, end: block.laps.isEmpty ? start : next ?? runEnd, zone: zone,
            heartRateRange: short ? nil : heartRateRange(block.prescribed?.target, zone: zone, zones: zones)
        )
    }
}

private func isShort(_ block: WorkoutBlock) -> Bool {
    if case let .time(seconds)? = block.prescribed?.duration { return seconds <= C.shortRepeatMaximumSeconds }
    if case let .distance(meters)? = block.prescribed?.duration, block.distance > 0, block.seconds > 0 {
        return block.seconds / block.distance * meters <= C.shortRepeatMaximumSeconds
    }
    return block.seconds > 0 && block.seconds <= C.shortRepeatMaximumSeconds
}

private func targetZone(_ target: StepTarget?, zoneForPace: (Double) -> Int?) -> Int? {
    switch target {
    case let .heartRateZone(zone): return zone
    case let .speed(low, high):
        guard low > 0, high > 0 else { return nil }
        return zoneForPace((AnalysisConstants.metersPerKilometer / low + AnalysisConstants.metersPerKilometer / high) / 2)
    default: return nil
    }
}

private func heartRateRange(_ target: StepTarget?, zone: Int?, zones: HeartRateZones?) -> (low: Int, high: Int?)? {
    switch target {
    case let .heartRateBpm(low, high):
        return (low, high > 0 ? high : nil)
    case let .heartRatePercentMax(low, high):
        guard let maximum = zones?.maxHeartRate else { return nil }
        return (low * maximum / 100, high > 0 ? high * maximum / 100 : nil)
    case .speed where zone == C.paceOnlyZone:
        return nil
    default:
        guard let zone, let floors = zones?.floors, floors.indices.contains(zone - 1) else { return nil }
        return (floors[zone - 1], zone < floors.count ? floors[zone] - 1 : nil)
    }
}

private func isSplitContinuous(_ mains: [SessionEffortBlock], positions: [Int]) -> Bool {
    guard Set(mains.map { sizeKey($0.block) }).count > 1, mains.allSatisfy({ $0.target == mains[0].target }) else { return false }
    return zip(positions, positions.dropFirst()).allSatisfy { $1 == $0 + 1 }
}

private func sizeKey(_ block: WorkoutBlock) -> String {
    switch block.prescribed?.duration {
    case let .distance(meters): "\(Int(meters.rounded()))m"
    case let .time(seconds): "\(Int(seconds.rounded()))s"
    default: "\(Int((block.distance / C.openSizeStep).rounded()))"
    }
}

private func continuousReview(_ mains: [SessionEffortBlock], window: ClosedRange<Double>, slices: [SessionEffortSlice], planned: Bool) -> SessionEffortReview? {
    let inside = clipped(slices, from: window.lowerBound, to: window.upperBound)
    guard let first = inside.first, let last = inside.last else { return nil }
    let meters = last.distance + last.meters - first.distance
    let comparison = meters >= C.continuousMinimumMeters && (!planned || !mains.isEmpty) ? halves(inside, from: first.distance, meters: meters) : nil
    let target = mains.first?.target
    let end = last.x + last.seconds - first.x
    let bands = mains.first.map { main in
        (heartRate: main.heartRateRange.map { SessionEffortBand(from: 0, to: end, low: Double($0.low), high: $0.high.map(Double.init)) },
         pace: paceBand(main.target, from: 0, to: end))
    }
    return SessionEffortReview(
        kind: .continuous, planned: planned, onlyShortRepeats: false, comparison: comparison, groups: [],
        completed: mains.filter(\.completed).count, total: mains.count,
        targeted: mains.filter { $0.target != .open }.count, onTarget: mains.filter { $0.block.status == .inTarget }.count,
        target: target, targetZone: mains.first?.zone,
        chart: SessionEffortChart(
            end: end, meters: meters, heartRate: heartRatePoints(inside, origin: first.x),
            pace: [paceTrace(inside, origin: first.x)].filter { !$0.isEmpty },
            heartRateBands: [bands?.heartRate].compactMap { $0 }, paceBands: [bands?.pace].compactMap { $0 },
            marks: (mains.count == 1 ? lapMarks(mains[0], slices: inside, origin: first.x) : nil) ?? kilometerMarks(inside, origin: first.x)
        ),
        targetTime: targetTime(mains, slices: slices)
    )
}

private func halves(_ slices: [SessionEffortSlice], from start: Double, meters: Double) -> SessionEffortComparison? {
    let middle = start + meters / 2
    let opening = slices.filter { $0.distance + $0.meters / 2 < middle }
    let closing = slices.filter { $0.distance + $0.meters / 2 >= middle }
    guard let openingPace = pace(opening), let closingPace = pace(closing) else { return nil }
    return comparison(
        SessionEffortSide(ordinal: 1, paceSeconds: openingPace, heartRate: meanHeartRate(opening.filter { $0.distance >= start + C.heartRateSkippedMeters })),
        SessionEffortSide(ordinal: 2, paceSeconds: closingPace, heartRate: meanHeartRate(closing)),
        steadyBetween: true
    )
}

private func blocksReview(_ mains: [SessionEffortBlock], slices: [SessionEffortSlice]) -> SessionEffortReview? {
    let groups = grouped(mains)
    let short = mains.allSatisfy { isShort($0.block) }
    let kind: SessionEffortKind = groups.count > 1 ? .differentBlocks : short ? .shortRepeats : .equalBlocks
    let completed = mains.filter(\.completed)
    let executed = mains.filter(\.executed)
    guard let first = executed.first, let last = executed.last else { return nil }
    let window = kind == .shortRepeats ? slices.filter { $0.start >= first.start && $0.start < last.end } : slices
    guard let opening = window.first, let closing = window.last else { return nil }
    let sameTarget = mains.allSatisfy { $0.target == mains[0].target }
    let spans = executed.compactMap { main -> (main: SessionEffortBlock, slices: [SessionEffortSlice])? in
        let inside = clipped(window, from: main.start, to: main.end)
        return inside.isEmpty ? nil : (main, inside)
    }
    return SessionEffortReview(
        kind: kind, planned: true, onlyShortRepeats: short,
        comparison: kind == .differentBlocks ? nil : blockComparison(completed, short: kind == .shortRepeats),
        groups: kind == .differentBlocks && groups.count <= C.maximumGroups ? groups.compactMap { sessionEffortGroup($0, onlyShortRepeats: short) } : [],
        completed: completed.count, total: mains.count,
        targeted: completed.filter { $0.target != .open }.count,
        onTarget: completed.filter { $0.block.status == .inTarget }.count,
        target: sameTarget ? mains[0].target : nil, targetZone: sameTarget ? mains.compactMap(\.zone).first : nil,
        chart: SessionEffortChart(
            end: closing.x + closing.seconds - opening.x,
            meters: closing.distance + closing.meters - opening.distance,
            heartRate: heartRatePoints(window, origin: opening.x),
            pace: spans.map { blockTrace($0.main, slices: $0.slices, origin: opening.x) },
            heartRateBands: spans.compactMap { span in
                span.main.heartRateRange.map {
                    SessionEffortBand(
                        from: start(span.slices, origin: opening.x), to: end(span.slices, origin: opening.x),
                        low: Double($0.low), high: $0.high.map(Double.init)
                    )
                }
            },
            paceBands: spans.compactMap { paceBand($0.main.target, from: start($0.slices, origin: opening.x), to: end($0.slices, origin: opening.x)) },
            marks: spans.map { blockMark($0.main, slices: $0.slices, origin: opening.x) }
        ),
        targetTime: targetTime(completed, slices: slices)
    )
}

private func grouped(_ mains: [SessionEffortBlock]) -> [[SessionEffortBlock]] {
    var groups: [[SessionEffortBlock]] = []
    for main in mains {
        if let index = groups.firstIndex(where: { $0[0].target == main.target && sizeKey($0[0].block) == sizeKey(main.block) }) {
            groups[index].append(main)
        } else {
            groups.append([main])
        }
    }
    return groups
}

private func sessionEffortGroup(_ mains: [SessionEffortBlock], onlyShortRepeats: Bool) -> SessionEffortGroup? {
    let completed = mains.filter(\.completed)
    guard let first = completed.first else { return nil }
    let seconds = completed.reduce(0) { $0 + $1.block.seconds }
    let distance = completed.reduce(0) { $0 + $1.block.distance }
    let measured = isShort(first.block) ? [] : completed.filter { $0.block.avgHeartRate != nil }
    let measuredSeconds = measured.reduce(0) { $0 + $1.block.seconds }
    let beats = measured.reduce(0) { $0 + Double($1.block.avgHeartRate ?? 0) * $1.block.seconds }
    let statuses = completed.map(\.block.status)
    let heartRate = onlyShortRepeats ? completed.compactMap(\.block.maxHeartRate).max()
        : measuredSeconds > 0 ? Int((beats / measuredSeconds).rounded()) : nil
    let sameStatus = statuses.allSatisfy { $0 == statuses[0] }
    return SessionEffortGroup(
        completed: completed.count, total: mains.count, size: first.block.prescribed?.duration ?? .open, target: first.target, zone: first.zone,
        paceSeconds: seconds / distance * AnalysisConstants.metersPerKilometer, heartRate: heartRate,
        status: sameStatus ? statuses[0] : targetStatus(first.target, avgSpeed: distance / seconds, avgHeartRate: heartRate, zones: nil),
        onTarget: statuses.filter { $0 == .inTarget }.count, sameStatus: sameStatus
    )
}

private func blockComparison(_ completed: [SessionEffortBlock], short: Bool) -> SessionEffortComparison? {
    guard completed.count > 1, let first = completed.first, let last = completed.last else { return nil }
    let paces = completed.map { $0.paceSeconds.rounded() }
    let side = { (main: SessionEffortBlock) in
        SessionEffortSide(ordinal: main.ordinal, paceSeconds: main.paceSeconds, heartRate: short ? main.block.maxHeartRate : main.block.avgHeartRate)
    }
    return comparison(side(first), side(last), steadyBetween: (paces.max() ?? 0) - (paces.min() ?? 0) <= C.paceClear)
}

private func comparison(_ first: SessionEffortSide, _ last: SessionEffortSide, steadyBetween: Bool) -> SessionEffortComparison {
    let delta = last.paceSeconds.rounded() - first.paceSeconds.rounded()
    let pace: SessionEffortPaceTrend = switch abs(delta) {
    case ..<C.paceNoticeable: .same
    case ..<C.paceClear: delta > 0 ? .slightlySlower : .slightlyFaster
    default: delta > 0 ? .slower : .faster
    }
    var heartRate: SessionEffortHeartRateTrend?
    if let from = first.heartRate, let to = last.heartRate {
        heartRate = abs(Double(to - from)) < C.heartRateNoticeable ? .same : to > from ? .higher : .lower
    }
    return SessionEffortComparison(first: first, last: last, pace: pace, heartRate: heartRate, steadyBetween: steadyBetween)
}
